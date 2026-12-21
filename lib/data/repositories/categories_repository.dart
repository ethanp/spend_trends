import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/conscious_spending_area.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/sqlite_async.dart';
import 'package:uuid/uuid.dart';
import 'package:finances/data/sync/spend_data_changed.dart';

class CategoriesRepository(final SqliteConnection _localDatabase) {
  final _uuid = const Uuid();

  Future<List<SpendCategory>> listActive() async {
    final categoryRows = await _localDatabase.getAll('''
      SELECT * FROM categories
      WHERE archived = 0
      ORDER BY sort_order ASC, name COLLATE NOCASE
      ''');
    return categoryRows.map(_categoryFromRow).toList();
  }

  Future<List<SpendCategory>> listAll() async {
    final categoryRows = await _localDatabase.getAll(
      'SELECT * FROM categories ORDER BY sort_order ASC',
    );
    return categoryRows.map(_categoryFromRow).toList();
  }

  Future<void> upsertCategory(SpendCategory category) async {
    await _localDatabase.upsert('categories', {
      'id': category.id,
      'name': category.name,
      'sort_order': category.sortOrder,
      'archived': category.archived ? 1 : 0,
      'color_token': category.colorToken,
      'conscious_spending_area': category.consciousSpendingArea?.storageValue,
    });
  }

  Future<SpendCategory> createCategory({required String name}) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Category name is required.');
    }
    if (SpecialCategory.isReservedName(trimmedName)) {
      throw ArgumentError(
        '"$trimmedName" is a built-in category and cannot be recreated.',
      );
    }
    final active = await listActive();
    var nextSortOrder = 0;
    for (final category in active) {
      if (category.sortOrder >= nextSortOrder) {
        nextSortOrder = category.sortOrder + 1;
      }
    }
    final category = SpendCategory(
      id: _uuid.v4(),
      name: trimmedName,
      sortOrder: nextSortOrder,
      archived: false,
    );
    await upsertCategory(category);
    return category;
  }

  Future<void> renameCategory({
    required String categoryId,
    required String name,
  }) async {
    if (SpecialCategory.lockedIds.contains(categoryId)) {
      throw StateError('Built-in categories cannot be renamed.');
    }
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Category name is required.');
    }
    final reservedId = SpecialCategory.idForReservedName(trimmedName);
    if (reservedId != null && reservedId != categoryId) {
      throw ArgumentError(
        '"$trimmedName" is reserved for a built-in category.',
      );
    }
    final existingCategory = await _requireCategory(categoryId);
    await upsertCategory(existingCategory.copyWith(name: trimmedName));
  }

  Future<void> setConsciousSpendingArea({
    required String categoryId,
    ConsciousSpendingArea? area,
  }) async {
    final existingCategory = await _requireCategory(categoryId);
    await upsertCategory(
      existingCategory.copyWith(
        consciousSpendingArea: area,
        clearConsciousSpendingArea: area == null,
      ),
    );
  }

  /// Move all spend/rules from [fromCategoryId] into [intoCategoryId],
  /// then hard-delete the source category. Use when retiring a duplicate
  /// (e.g. "Dining" → "Restaurants").
  Future<void> mergeCategoryInto({
    required String fromCategoryId,
    required String intoCategoryId,
  }) async {
    if (fromCategoryId == intoCategoryId) {
      throw ArgumentError('Cannot merge a category into itself.');
    }
    if (SpecialCategory.isSpecialId(fromCategoryId)) {
      throw StateError('Built-in categories cannot be merged away.');
    }
    await _ensureCategoriesExist(fromCategoryId, intoCategoryId);
    await _moveTransactionsAndRules(
      fromCategoryId: fromCategoryId,
      intoCategoryId: intoCategoryId,
    );
    await _localDatabase.execute('DELETE FROM categories WHERE id = ?', [
      fromCategoryId,
    ]);
  }

  Future<void> _ensureCategoriesExist(
    String fromCategoryId,
    String intoCategoryId,
  ) async {
    final fromRow = await _localDatabase.getOptional(
      'SELECT id FROM categories WHERE id = ? LIMIT 1',
      [fromCategoryId],
    );
    final intoRow = await _localDatabase.getOptional(
      'SELECT id FROM categories WHERE id = ? LIMIT 1',
      [intoCategoryId],
    );
    if (fromRow == null || intoRow == null) {
      throw StateError('Both categories must exist to merge.');
    }
  }

  Future<void> _moveTransactionsAndRules({
    required String fromCategoryId,
    required String intoCategoryId,
  }) async {
    await _localDatabase.execute(
      'UPDATE transactions SET category_id = ? WHERE category_id = ?',
      [intoCategoryId, fromCategoryId],
    );
    await _localDatabase.execute(
      'UPDATE categorization_rules SET category_id = ? WHERE category_id = ?',
      [intoCategoryId, fromCategoryId],
    );
  }

  Future<List<CategorizationRule>> listRules() async {
    final ruleRows = await _localDatabase.getAll(
      'SELECT * FROM categorization_rules ORDER BY pattern',
    );
    return ruleRows.map(_ruleFromRow).toList();
  }

  /// Upserts and deletes rules in one write. Use [Categorizer.applyRuleChanges]
  /// so the transactions the rules move are rewritten too.
  Future<void> writeRuleChanges({
    required List<CategorizationRule> upserts,
    required Set<String> deletedRuleIds,
  }) async {
    await _localDatabase.writeTransaction((tx) async {
      for (final rule in upserts) {
        final ruleColumns = [
          rule.matchType.storageValue,
          rule.pattern,
          rule.categoryId,
          rule.accountId,
          rule.note,
          rule.excludesFromLifestyleCosts ? 1 : 0,
        ];
        final existingRow = await tx.getOptional(
          'SELECT id FROM categorization_rules WHERE id = ?',
          [rule.id],
        );
        // UPDATE vs INSERT (not REPLACE) so PowerSync uploads the right op.
        if (existingRow != null) {
          await tx.execute(
            '''
            UPDATE categorization_rules
            SET match_type = ?, pattern = ?, category_id = ?, account_id = ?,
                note = ?, excludes_from_lifestyle_costs = ?
            WHERE id = ?
            ''',
            [...ruleColumns, rule.id],
          );
          continue;
        }
        await tx.execute(
          '''
          INSERT INTO categorization_rules
            (id, match_type, pattern, category_id, account_id, note,
             excludes_from_lifestyle_costs)
          VALUES (?, ?, ?, ?, ?, ?, ?)
          ''',
          [rule.id, ...ruleColumns],
        );
      }
      for (final ruleId in deletedRuleIds) {
        await tx.execute('DELETE FROM categorization_rules WHERE id = ?', [
          ruleId,
        ]);
      }
    });
  }

  Future<SpendCategory> _requireCategory(String categoryId) async {
    final row = await _localDatabase.getOptional(
      'SELECT * FROM categories WHERE id = ? LIMIT 1',
      [categoryId],
    );
    if (row == null) {
      throw StateError('Category not found.');
    }
    return _categoryFromRow(row);
  }

  static SpendCategory _categoryFromRow(dynamic row) {
    final columns = (row as Map).cast<String, Object?>();
    return SpendCategory(
      id: columns['id'] as String,
      name: columns['name'] as String,
      sortOrder: columns['sort_order'].asInt(),
      archived: columns['archived'].asInt() == 1,
      colorToken: columns['color_token'] as String?,
      consciousSpendingArea: ConsciousSpendingArea.fromStorage(
        columns['conscious_spending_area'] as String?,
      ),
    );
  }

  static CategorizationRule _ruleFromRow(dynamic row) {
    final columns = (row as Map).cast<String, Object?>();
    return CategorizationRule(
      id: columns['id'] as String,
      matchType: RuleMatchType.fromStorage(columns['match_type'] as String),
      pattern: columns['pattern'] as String,
      categoryId: columns['category_id'] as String,
      accountId: columns['account_id'] as String?,
      note: columns['note'] as String?,
      excludesFromLifestyleCosts:
          columns['excludes_from_lifestyle_costs'].asIntOrNull() == 1,
    );
  }
}

final categoriesRepositoryProvider = FutureProvider<CategoriesRepository>((
  ref,
) async {
  final database = await ref.watch(powerSyncDatabaseProvider.future);
  return CategoriesRepository(database);
});

final categoriesListProvider = FutureProvider<List<SpendCategory>>((ref) async {
  ref.watch(spendDataChangedProvider);
  final repository = await ref.watch(categoriesRepositoryProvider.future);
  return repository.listActive();
});

final categorizationRulesProvider = FutureProvider<List<CategorizationRule>>((
  ref,
) async {
  ref.watch(spendDataChangedProvider);
  final repository = await ref.watch(categoriesRepositoryProvider.future);
  return repository.listRules();
});
