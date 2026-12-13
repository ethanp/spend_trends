import 'dart:convert';

import 'package:finances/domain/transactions/canceling_merchant_pairs.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/data/llm/category_suggest_prompt.dart';
import 'package:finances/data/llm/llm_errors.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:http/http.dart' as http;
import 'package:ethan_sync/ethan_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _logger = ELogger('SuggestMerchantCategories');

class const CategorySuggestion({
  required final String merchant,
  required final String categoryName,

  /// Null when this suggestion would create a new category on accept.
  final String? categoryId,

  /// Amounts of uncategorized transactions for [merchant], newest first.
  final List<int> transactionAmountCents = const [],
}) {
  bool get createsCategory => categoryId == null;

  int get totalAmountCents =>
      transactionAmountCents.fold<int>(0, (sum, amount) => sum + amount);

  CategorySuggestion withCategoryId(String categoryId) => CategorySuggestion(
    merchant: merchant,
    categoryId: categoryId,
    categoryName: categoryName,
    transactionAmountCents: transactionAmountCents,
  );

  CategorySuggestion withTransactionAmounts(List<int> amounts) =>
      CategorySuggestion(
        merchant: merchant,
        categoryId: categoryId,
        categoryName: categoryName,
        transactionAmountCents: amounts,
      );
}

class SuggestMerchantCategories({
  required final String proxyUrl,
  required final String appName,
  required final String appSecret,
  required final String clientId,
  required final AccountsRepository _accountsRepository,
  required final CategoriesRepository _categoriesRepository,
  required final TransactionsRepository _transactionsRepository,
  http.Client? httpClient,
}) {
  final http.Client _httpClient = httpClient ?? http.Client();
  final _prompt = const CategorySuggestPrompt();

  Future<List<CategorySuggestion>> forUncategorizedMerchants({
    int limit = 40,
  }) async {
    final categories = await _categoriesRepository.listActive();
    final suggestableCategories = [
      for (final category in categories)
        if (!category.isCatchAll) category,
    ];
    final categoryByName = {
      for (final category in suggestableCategories)
        CategoryName(category.name).normalized: category,
    };

    final merchants = await _uncategorizedMerchants(limit: limit);
    if (merchants.isEmpty) return const [];

    final response = await _requestCategorySuggestions(
      categories: suggestableCategories,
      merchants: merchants,
    );
    _ensureSuccessfulChatResponse(response);

    final parsed = _parseSuggestions(response.body, categoryByName);
    return _attachTransactionAmounts(parsed);
  }

  Future<List<CategorySuggestion>> _attachTransactionAmounts(
    List<CategorySuggestion> suggestions,
  ) async {
    if (suggestions.isEmpty) return suggestions;
    final amountsByMerchant = <String, List<int>>{};
    for (final transaction in await _uncategorizedCandidates()) {
      amountsByMerchant
          .putIfAbsent(transaction.normalizedMerchant, () => [])
          .add(transaction.amountCents);
    }
    return suggestions.mapL(
      (suggestion) => suggestion.withTransactionAmounts(
        amountsByMerchant[suggestion.merchant] ?? const [],
      ),
    );
  }

  /// Creates any new categories, returning suggestions with concrete ids.
  Future<List<CategorySuggestion>> createMissingCategories(
    List<CategorySuggestion> suggestions,
  ) async {
    final active = await _categoriesRepository.listActive();
    final byName = <String, SpendCategory>{
      for (final category in active)
        CategoryName(category.name).normalized: category,
    };
    final resolved = <CategorySuggestion>[];
    for (final suggestion in suggestions) {
      if (suggestion.categoryId != null) {
        resolved.add(suggestion);
        continue;
      }
      final key = CategoryName(suggestion.categoryName).normalized;
      final existingCategory = byName[key];
      if (existingCategory != null) {
        resolved.add(suggestion.withCategoryId(existingCategory.id));
        continue;
      }
      final created = await _categoriesRepository.createCategory(
        name: suggestion.categoryName,
      );
      byName[key] = created;
      resolved.add(suggestion.withCategoryId(created.id));
    }
    return resolved;
  }

  Future<List<String>> _uncategorizedMerchants({required int limit}) async {
    final merchants = <String>{};
    for (final transaction in await _uncategorizedCandidates()) {
      merchants.add(transaction.normalizedMerchant);
      if (merchants.length >= limit) break;
    }
    return merchants.toList();
  }

  /// Uncategorized txns after dropping same-day canceling pairs.
  Future<List<BankTransaction>> _uncategorizedCandidates({
    int limit = 500,
  }) async {
    final investmentAccountIds = {
      for (final account in await _accountsRepository.listAccounts())
        if (account.isInvestment) account.id,
    };
    final withoutNoise = CancelingMerchantPairs.excludingCancelingPairs(
      await _transactionsRepository.listAll(limit: limit),
      investmentAccountIds: investmentAccountIds,
    );
    return [
      for (final transaction in withoutNoise)
        if (transaction.isUncategorized &&
            transaction.normalizedMerchant.isNotEmpty)
          transaction,
    ];
  }

  Future<http.Response> _requestCategorySuggestions({
    required List<SpendCategory> categories,
    required List<String> merchants,
  }) {
    return _postChatCompletions([
      {'role': 'system', 'content': _prompt.buildSystemPrompt()},
      {
        'role': 'user',
        'content': _prompt.buildUserPrompt(
          categoryNames: categories.map((category) => category.name).toList(),
          merchants: merchants,
        ),
      },
    ]);
  }

  void _ensureSuccessfulChatResponse(http.Response response) {
    if (response.statusCode == 429) throw RateLimitedException();
    if (response.statusCode == 401) {
      throw LlmException('LLM authentication failed.');
    }
    if (response.statusCode != 200) {
      throw LlmException(
        'Category suggestion failed (${response.statusCode}).',
      );
    }
  }

  Future<http.Response> _postChatCompletions(
    List<Map<String, String>> messages,
  ) async {
    final url = Uri.parse('$proxyUrl/v1/chat/completions');
    _logger.log('Calling LLM proxy at $url');
    return _httpClient
        .post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'X-App-Name': appName,
            'X-App-Token': appSecret,
            'X-Client-ID': clientId,
          },
          body: jsonEncode({
            'model': 'gpt-6-luna',
            'reasoning_effort': 'none',
            'messages': messages,
            'response_format': {'type': 'json_object'},
            'max_completion_tokens': 1500,
          }),
        )
        .timeout(const Duration(seconds: 60));
  }

  List<CategorySuggestion> _parseSuggestions(
    String body,
    Map<String, SpendCategory> categoryByName,
  ) {
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final content = decoded['choices']?[0]?['message']?['content'] as String?;
    if (content == null || content.isEmpty) {
      throw LlmException('Empty LLM response.');
    }
    final payload = jsonDecode(content) as Map<String, dynamic>;
    final suggestions = payload['suggestions'] as List<dynamic>? ?? [];
    final results = <CategorySuggestion>[];
    for (final item in suggestions.whereType<Map<String, dynamic>>()) {
      final merchant = (item['merchant'] as String).toUpperCase();
      final categoryName = (item['category'] as String).trim();
      if (merchant.isEmpty || categoryName.isEmpty) continue;
      if (CategoryName(categoryName).isCatchAll) continue;

      final existingCategory =
          categoryByName[CategoryName(categoryName).normalized];
      if (existingCategory != null) {
        results.add(
          CategorySuggestion(
            merchant: merchant,
            categoryId: existingCategory.id,
            categoryName: existingCategory.name,
          ),
        );
        continue;
      }

      if (!_isPlausibleNewCategoryName(categoryName)) continue;
      results.add(
        CategorySuggestion(
          merchant: merchant,
          categoryName: _titleCaseCategoryName(categoryName),
        ),
      );
    }
    return results;
  }

  static bool _isPlausibleNewCategoryName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    if (SpecialCategory.isReservedName(trimmed)) return false;
    if (CategoryName(trimmed).isCatchAll) return false;
    final words = trimmed.split(RegExp(r'\s+'));
    if (words.length > 4) return false;
    if (trimmed.length > 40) return false;
    return true;
  }

  static String _titleCaseCategoryName(String name) {
    return name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map((word) {
          final lower = word.toLowerCase();
          return '${lower[0].toUpperCase()}${lower.substring(1)}';
        })
        .join(' ');
  }

  void close() => _httpClient.close();
}

final suggestMerchantCategoriesProvider =
    FutureProvider<SuggestMerchantCategories?>((ref) async {
      final secret = dotenv.env['LLM_APP_SECRET']?.trim();
      if (secret == null || secret.isEmpty) return null;

      String? proxyUrl;
      if (DotEnvSyncBootstrap.isConfigured()) {
        try {
          proxyUrl = ref.watch(backendEndpointsProvider).llmProxyUrl;
        } catch (error) {
          // Backend endpoints may be unresolvable; fall back to SERVER_HOST_LAN below.
          _logger.warn('Backend LLM proxy URL unavailable: $error');
        }
      }
      proxyUrl ??= () {
        final host = dotenv.env['SERVER_HOST_LAN']?.trim();
        if (host == null || host.isEmpty) return null;
        return 'http://$host:3002';
      }();
      if (proxyUrl == null) return null;

      final suggest = SuggestMerchantCategories(
        proxyUrl: proxyUrl,
        appName: dotenv.env['LLM_APP_NAME']?.trim() ?? 'spend_trends',
        appSecret: secret,
        clientId: 'budgets-device',
        accountsRepository: await ref.watch(accountsRepositoryProvider.future),
        categoriesRepository: await ref.watch(
          categoriesRepositoryProvider.future,
        ),
        transactionsRepository: await ref.watch(
          transactionsRepositoryProvider.future,
        ),
      );
      ref.onDispose(suggest.close);
      return suggest;
    });
