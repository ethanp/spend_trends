import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/transactions/transaction.dart';

/// Shared column widths for Activity list rows so cells align.
///
/// [measure] captures natural (no-ellipsis) widths. [allocate] shrinks those
/// into a concrete pane width when the window is too narrow to fit everything.
class const ActivityColumnWidths({
  required final double category,
  required final double account,
  required final double title,
  required final double amount,
}) {
  static const titleFloor = 200.0;
  static const _categoryColorBarWidth = 5.0;
  static const _surfaceBorder = 2.0;
  static const _scrollbarGutter = 16.0;
  static const _fitSlack = 32.0;
  static const _ruleTrailing = 72.0;
  static const _listHorizontalPad = ELayout.spaceLg * 2;
  static const _rowHorizontalPad = ELayout.spaceMd * 2;
  static const _gaps = ELayout.spaceSm * 2 + ELayout.spaceMd;

  static double get _colorBarAndInsetsWidth =>
      _categoryColorBarWidth +
      _surfaceBorder +
      _scrollbarGutter +
      _fitSlack +
      _listHorizontalPad +
      _rowHorizontalPad +
      _ruleTrailing +
      _gaps;

  /// Pane width that shows every measured cell without ellipsis.
  double get contentFitWidth =>
      _colorBarAndInsetsWidth + category + account + title + amount;

  /// Each column's widest cell as the list's [Text]s at [context] lay it
  /// out, rounded up to whole pixels.
  static ActivityColumnWidths measure(
    BuildContext context, {
    required List<BankTransaction> transactions,
    required Map<String, Account> accounts,
    required Map<String, SpendCategory> categories,
  }) {
    final categoryStyle = EText.caption.copyWith(fontWeight: FontWeight.w600);
    final accountStyle = EText.caption;
    final titleStyle = EText.body.medium.copyWith(fontWeight: FontWeight.w600);
    final amountStyle = EText.body.medium.copyWith(
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    var categoryWidth = 'Uncategorized'.laidOutWidthIn(context, categoryStyle);
    var accountWidth = 0.0;
    var titleWidth = titleFloor;
    var amountWidth = formatCents(0).laidOutWidthIn(context, amountStyle);

    for (final transaction in transactions) {
      final categoryName =
          categories[transaction.categoryId]?.name ?? 'Uncategorized';
      final categoryPaint = categoryName.laidOutWidthIn(context, categoryStyle);
      if (categoryPaint > categoryWidth) categoryWidth = categoryPaint;

      final account = accounts[transaction.accountId];
      if (account != null) {
        final accountPaint = account.displayNameWithInstitution.laidOutWidthIn(
          context,
          accountStyle,
        );
        if (accountPaint > accountWidth) accountWidth = accountPaint;
      }

      final merchantName = transaction.rawDescription.isEmpty
          ? transaction.normalizedMerchant
          : transaction.rawDescription;
      final titlePaint = merchantName.laidOutWidthIn(context, titleStyle);
      if (titlePaint > titleWidth) titleWidth = titlePaint;

      final amountPaint = formatCents(transaction.amountCents)
          .laidOutWidthIn(context, amountStyle);
      if (amountPaint > amountWidth) amountWidth = amountPaint;
    }

    return ActivityColumnWidths(
      category: categoryWidth.ceilToDouble(),
      account: accountWidth.ceilToDouble(),
      title: math.max(titleFloor, titleWidth.ceilToDouble()),
      amount: amountWidth.ceilToDouble(),
    );
  }

  /// The same columns with the category column dropped, for a list where
  /// every row has the same category.
  ActivityColumnWidths withoutCategory() => ActivityColumnWidths(
    category: 0,
    account: account,
    title: title,
    amount: amount,
  );

  /// Column sizes for a concrete list pane width. Prefers natural widths;
  /// shrinks title first, then category/account together, when space is short.
  ActivityColumnWidths allocate(double listPaneWidth) {
    final inner = math.max(0.0, listPaneWidth - _colorBarAndInsetsWidth);
    final afterAmount = math.max(0.0, inner - amount);
    final naturalFlexible = category + account + title;

    if (naturalFlexible <= afterAmount) {
      return ActivityColumnWidths(
        category: category,
        account: account,
        title: title,
        amount: amount,
      );
    }

    final categoryAccount = category + account;
    if (categoryAccount + titleFloor <= afterAmount) {
      return ActivityColumnWidths(
        category: category,
        account: account,
        title: afterAmount - categoryAccount,
        amount: amount,
      );
    }

    final flexibleBudget = math.max(0.0, afterAmount - titleFloor);
    if (categoryAccount <= 0) {
      return ActivityColumnWidths(
        category: 0,
        account: 0,
        title: afterAmount,
        amount: amount,
      );
    }

    final scale = flexibleBudget / categoryAccount;
    return ActivityColumnWidths(
      category: category * scale,
      account: account * scale,
      title: titleFloor,
      amount: amount,
    );
  }
}
