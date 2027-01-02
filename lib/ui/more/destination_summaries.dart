import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/simplefin/simplefin_models.dart';
import 'package:finances/domain/transactions/recurring_payments.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/activity/activity_visible_transactions.dart';
import 'package:finances/ui/amazon_orders/amazon_order_reading_provider.dart';
import 'package:finances/ui/banks/connection_status.dart';
import 'package:finances/ui/banks/simplefin_auth_required_card.dart';
import 'package:finances/ui/recurring/recurring_payments_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class const RecurringSummary() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<RecurringPayments> recurring = ref.watch(
      recurringPaymentsProvider,
    );
    final RecurringPayments? schedule = recurring.value;
    if (schedule == null) return _SummaryLines.awaiting(recurring);
    if (schedule.bills.isEmpty) {
      return const _SummaryLines(caption: 'No regular payments found');
    }
    return _SummaryLines(
      caption: _SummaryLines.counted(
        schedule.bills.length,
        'payment',
        'payments',
      ),
      figure: '${formatCents(schedule.monthlyCents)} a month',
    );
  }
}

class const BanksSummary() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ConnectionStatus> connection = ref.watch(
      connectionStatusProvider,
    );
    final ConnectionStatus? status = connection.value;
    if (status == null) return _SummaryLines.awaiting(connection);
    final String accounts = _SummaryLines.counted(
      status.accounts.length,
      'account',
      'accounts',
    );
    if (!status.isConnected) {
      return _SummaryLines(caption: accounts, figure: 'No bank connected');
    }
    final int banksToSignInTo = SimpleFinAuthConnections.fromErrors(
      status.errors,
    ).unacknowledged(ref.watch(acknowledgedSimpleFinAuthBanksProvider)).length;
    if (banksToSignInTo > 0) {
      return _SummaryLines(
        caption: accounts,
        figure:
            '${_SummaryLines.counted(banksToSignInTo, 'bank needs', 'banks need')} sign-in',
        needsAttention: true,
      );
    }
    if (status.lastPullFailed) {
      return _SummaryLines(
        caption: accounts,
        figure: 'Last pull failed',
        needsAttention: true,
      );
    }
    final String? reasonToReadOrders = ref
        .watch(amazonOrderReadingProvider)
        .value
        ?.reasonToRunExtension;
    if (reasonToReadOrders != null) {
      return _SummaryLines(
        caption: accounts,
        figure: reasonToReadOrders,
        needsAttention: true,
      );
    }
    return _SummaryLines(
      caption: accounts,
      figure: status.lastSyncedAt == null
          ? 'Never synced'
          : 'Updated ${status.lastSyncedAt!.relativeTimeAgo()}',
    );
  }
}

/// Charges without a category, counted the way Activity's filter lists them.
final _uncategorizedChargeCountProvider = Provider<AsyncValue<int>>(
  (ref) => ref
      .watch(activityBrowseDataProvider)
      .whenData(
        (browseData) => ActivityVisibleTransactionsQuery.uncategorized(
          transactions: browseData.transactions,
          accounts: browseData.accounts,
        ).length,
      ),
);

class const CategoriesSummary() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<int> categoryCount = ref.watch(
      categoriesListProvider.select(
        (categories) => categories.whenData((list) => list.length),
      ),
    );
    final AsyncValue<int> uncategorizedCount = ref.watch(
      _uncategorizedChargeCountProvider,
    );
    if (categoryCount.value == null) {
      return _SummaryLines.awaiting(categoryCount);
    }
    if (uncategorizedCount.value == null) {
      return _SummaryLines.awaiting(uncategorizedCount);
    }
    return _SummaryLines(
      caption: _SummaryLines.counted(
        categoryCount.requireValue,
        'category',
        'categories',
      ),
      figure: uncategorizedCount.requireValue == 0
          ? 'Everything is categorized'
          : '${uncategorizedCount.requireValue} uncategorized',
      needsAttention: uncategorizedCount.requireValue > 0,
    );
  }
}

class const SettingsSummary() extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      const _SummaryLines(caption: 'Sync, imports, app log');
}

/// A muted [caption] over the [figure] worth knowing before opening.
class const _SummaryLines({
  required final String caption,
  final String? figure,
  final bool needsAttention = false,
}) extends StatelessWidget {
  /// Holds both lines' height while figures load, so cards do not move.
  factory awaiting(AsyncValue<Object?> figures) => _SummaryLines(
    caption: figures.hasError ? 'Could not load' : ' ',
    figure: ' ',
  );

  static String counted(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(caption, style: EText.body.small.muted),
      if (figure != null)
        Text(
          figure!,
          style: EText.body.medium.copyWith(
            color: needsAttention ? EColors.warning : EColors.textPrimary,
          ),
        ),
    ],
  );
}
