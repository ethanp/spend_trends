import 'dart:isolate';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/transactions/recurring_payments.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Found off the main isolate: reading the whole history takes long enough to
/// hold up the More page and this screen as they open.
final recurringPaymentsProvider = FutureProvider<RecurringPayments>((
  ref,
) async {
  final CalendarDay today = ref.watch(comparisonTodayProvider);
  final ActivityBrowseData browseData = await ref.watch(
    activityBrowseDataProvider.future,
  );
  return _findOffMainIsolate(
    transactions: browseData.transactions,
    accounts: browseData.accounts,
    today: today,
  );
});

// Apart from the provider so the isolate's closure does not capture its ref.
Future<RecurringPayments> _findOffMainIsolate({
  required List<BankTransaction> transactions,
  required Map<String, Account> accounts,
  required CalendarDay today,
}) => Isolate.run(
  () => RecurringPayments(
    transactions: transactions,
    accounts: accounts,
    today: today,
  )..findAll(),
);

class const RecurringPaymentsScreen({final VoidCallback? onBack})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: EAppHeader(
      title: 'Recurring payments',
      leading: onBack == null
          ? const ESyncPhaseIcon()
          : BackButton(onPressed: onBack),
      automaticallyImplyLeading: false,
    ),
    body: ref
        .watch(recurringPaymentsProvider)
        .when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => ELoadErrorView(
            screenName: 'Recurring payments',
            error: error,
            stackTrace: stackTrace,
          ),
          data: _schedule,
        ),
  );

  Widget _schedule(RecurringPayments schedule) {
    final List<RecurringPayment> bills = schedule.bills;
    final review = schedule.payments
        .where((payment) => payment.needsReview)
        .toList();
    return EPageList(
      key: const PageStorageKey('recurring'),
      children: [
        EReadableMeasure(
          maxWidth: 980,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ELayout.spaceLg,
            children: [
              if (bills.isNotEmpty)
                _estimate(schedule, bills.length)
              else
                ECard(
                  kind: ESurfaceKind.row,
                  child: Text(
                    schedule.through == null
                        ? 'No payment history yet. Connect an account in Banks or import transactions in Settings.'
                        : 'No bills to total through ${DateFormat.yMMMd().format(schedule.through!.localMidnight)}. Most bills need three regular charges.',
                  ),
                ),
              if (bills.isNotEmpty) _group('Next expected', bills, schedule),
              if (review.isNotEmpty)
                _group('Review · outside the estimate', review, schedule),
            ],
          ),
        ),
      ],
    );
  }

  Widget _estimate(RecurringPayments schedule, int count) => ECard(
    kind: ESurfaceKind.row,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ELayout.spaceSm,
      children: [
        Text(
          '$count likely recurring ${count == 1 ? "payment" : "payments"}',
          style: EText.section,
        ),
        Wrap(
          spacing: 32,
          runSpacing: 8,
          children: [
            _rate(schedule.monthlyCents, 'per month'),
            _rate(schedule.annualCents, 'per year'),
          ],
        ),
        Text(
          'Based on the latest charges through ${DateFormat.yMMMd().format(schedule.through!.localMidnight)}. Regular purchases can look like bills. Expand a row to check.',
          style: EText.caption,
        ),
        if (schedule.today.daysSince(schedule.through!) > 2)
          Text(
            'History is ${schedule.today.daysSince(schedule.through!)} days behind. Refresh in Banks to check what is still active.',
            style: EText.body.medium,
          ),
      ],
    ),
  );

  Widget _rate(int cents, String period) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: formatCents(cents),
          style: EText.section.copyWith(fontSize: 24, color: EColors.accent),
        ),
        TextSpan(text: '  $period', style: EText.caption),
      ],
    ),
  );

  Widget _group(
    String title,
    List<RecurringPayment> payments,
    RecurringPayments schedule,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: ELayout.spaceSm,
    children: [
      Text(title, style: EText.section),
      if (payments.first.needsReview)
        Text(
          'Transfers may move money between your own accounts. Named payments without a clear schedule also appear here.',
          style: EText.caption,
        ),
      ECard(
        kind: ESurfaceKind.row,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final payment in payments) ...[
              if (payment != payments.first) const Divider(height: 1),
              _PaymentHistory(payment: payment, schedule: schedule),
            ],
          ],
        ),
      ),
    ],
  );
}

class const _PaymentHistory({
  required final RecurringPayment payment,
  required final RecurringPayments schedule,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final String account =
        schedule
            .accounts[payment.latest.accountId]
            ?.displayNameWithInstitution ??
        'Unknown account';
    final CalendarDay? next = payment.expected;
    final String timing = next == null
        ? 'Schedule unknown'
        : '${next.isBefore(schedule.today) ? "Check" : "Est."} ${_date(next)}';
    final String frequency = payment.frequency?.label ?? 'Imported series';
    final String source = payment.isTransfer ? '$account · Transfer' : account;
    return ExpansionTile(
      key: PageStorageKey(payment.latest.id),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: const Border(),
      title: _summary(source, frequency, timing),
      children: [_charges()],
    );
  }

  Widget _summary(String source, String frequency, String timing) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final bool wide = constraints.maxWidth >= 580;
          return Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.name,
                      style: EText.body.medium.copyWith(
                        fontWeight: EText.emphasisWeight,
                      ),
                    ),
                    Text(source, style: EText.caption),
                    if (!wide)
                      Text('$frequency · $timing', style: EText.caption),
                  ],
                ),
              ),
              if (wide)
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(frequency, style: EText.body.medium),
                      Text(timing, style: EText.caption),
                    ],
                  ),
                ),
              ELayout.hSpace.sm,
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatCents(-payment.latest.amountCents),
                    style: EText.body.medium,
                  ),
                  Text(
                    'Last ${_date(payment.latest.postedDay)}',
                    style: EText.caption,
                  ),
                ],
              ),
            ],
          );
        },
      );

  Widget _charges() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Column(
      children: [
        if (!payment.needsReview)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${formatCents(payment.annualCents)} per year at the latest price',
              style: EText.body.medium,
            ),
          ),
        for (final charge in payment.charges)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Text(_date(charge.postedDay), style: EText.caption),
                ELayout.hSpace.md,
                Expanded(
                  child: Text(charge.rawDescription, style: EText.caption),
                ),
                Text(
                  formatCents(-charge.amountCents),
                  style: EText.body.medium,
                ),
              ],
            ),
          ),
      ],
    ),
  );

  String _date(CalendarDay day) =>
      (day.year == schedule.today.year ? DateFormat.MMMd() : DateFormat.yMMMd())
          .format(day.localMidnight);
}
