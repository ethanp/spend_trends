import 'dart:convert';

import 'package:finances/domain/transactions/canceling_merchant_pairs.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/data/llm/category_suggest_prompt.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:ethan_utils/ethan_utils.dart';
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
  required final LlmProxy _llmProxy,
  required final AccountsRepository _accountsRepository,
  required final CategoriesRepository _categoriesRepository,
  required final TransactionsRepository _transactionsRepository,
}) {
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

    final String reply = await _llmProxy.askForJson(
      systemPrompt: _prompt.buildSystemPrompt(),
      userPrompt: _prompt.buildUserPrompt(
        categoryNames: suggestableCategories.mapL((category) => category.name),
        merchants: merchants,
      ),
      maxCompletionTokens: 1500,
    );
    final parsed = _parseSuggestions(reply, categoryByName);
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

  List<CategorySuggestion> _parseSuggestions(
    String reply,
    Map<String, SpendCategory> categoryByName,
  ) {
    final payload = jsonDecode(reply) as Map<String, dynamic>;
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
}

final suggestMerchantCategoriesProvider =
    FutureProvider<SuggestMerchantCategories?>((ref) async {
      if (dotenv.env['LLM_APP_SECRET'].trimmedOrEmpty.isEmpty) return null;

      final llmProxy = LlmProxy.fromEnv(
        appName: 'spend_trends',
        resolveBaseUrl: _syncedLlmProxyUrl(ref),
      );
      ref.onDispose(llmProxy.close);
      return SuggestMerchantCategories(
        llmProxy: llmProxy,
        accountsRepository: await ref.watch(accountsRepositoryProvider.future),
        categoriesRepository: await ref.watch(
          categoriesRepositoryProvider.future,
        ),
        transactionsRepository: await ref.watch(
          transactionsRepositoryProvider.future,
        ),
      );
    });

/// The proxy on the backend host sync is using; null when sync has none, so
/// that [LlmProxy] looks for the home server itself.
Future<String> Function()? _syncedLlmProxyUrl(Ref ref) {
  if (!DotEnvSyncBootstrap.isConfigured()) return null;
  try {
    final String proxyUrl = ref.watch(backendEndpointsProvider).llmProxyUrl;
    return () async => proxyUrl;
  } catch (error) {
    _logger.warn('Backend LLM proxy URL unavailable: $error');
    return null;
  }
}
