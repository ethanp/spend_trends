import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/transactions/transaction.dart';

/// Shared column widths for Activity list rows so cells align.
///
/// [measure] captures natural (no-ellipsis) widths. [allocate] shrinks those
/// into a concrete pane width when the window is too narrow to fit everything.
class const ActivityColumnWidths({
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
  static const _gaps = ELayout.spaceSm + ELayout.spaceMd;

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
      _colorBarAndInsetsWidth + account + title + amount;

  /// Each column's widest cell as the list's [Text]s at [context] lay it
  /// out, rounded up to whole pixels.
  static ActivityColumnWidths measure(
    BuildContext context, {
    required List<BankTransaction> transactions,
    required Map<String, Account> accounts,
  }) {
    final accountStyle = EText.caption;
    final titleStyle = EText.body.medium.copyWith(fontWeight: FontWeight.w600);
    final amountStyle = EText.body.medium.copyWith(
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    var accountWidth = 0.0;
    var titleWidth = titleFloor;
    var amountWidth = formatCents(0).laidOutWidthIn(context, amountStyle);

    for (final transaction in transactions) {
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
      account: accountWidth.ceilToDouble(),
      title: math.max(titleFloor, titleWidth.ceilToDouble()),
      amount: amountWidth.ceilToDouble(),
    );
  }

  /// Column sizes for a concrete list pane width. Prefers natural widths;
  /// shrinks title first, then account, when space is short.
  ActivityColumnWidths allocate(double listPaneWidth) {
    final inner = math.max(0.0, listPaneWidth - _colorBarAndInsetsWidth);
    final afterAmount = math.max(0.0, inner - amount);

    if (account + title <= afterAmount) return this;

    if (account + titleFloor <= afterAmount) {
      return ActivityColumnWidths(
        account: account,
        title: afterAmount - account,
        amount: amount,
      );
    }

    if (account <= 0) {
      return ActivityColumnWidths(
        account: 0,
        title: afterAmount,
        amount: amount,
      );
    }

    return ActivityColumnWidths(
      account: math.max(0.0, afterAmount - titleFloor),
      title: titleFloor,
      amount: amount,
    );
  }
}
