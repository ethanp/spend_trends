import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:material_ui/material_ui.dart';

import 'compared_figures.dart';

/// Which payees account for the change. A list of the largest charges
/// cannot show that when the added charges look like the old ones.
class const MerchantComparison({
  required final CategoryChange category,
  required final Map<String, int> lifestyleCents,
}) extends StatelessWidget {
  static const _previewCount = 5;

  @override
  Widget build(BuildContext context) {
    final earlier = _MerchantTotals.of(category.earlier, lifestyleCents);
    final later = _MerchantTotals.of(category.later, lifestyleCents);
    int change(String merchant) =>
        ((later[merchant]?.cents ?? 0) - (earlier[merchant]?.cents ?? 0)).abs();
    final List<String> merchants = {...earlier.keys, ...later.keys}.toList()
      ..sort((first, second) {
        final int byChange = change(second).compareTo(change(first));
        return byChange != 0 ? byChange : first.compareTo(second);
      });
    if (merchants.isEmpty) return const SizedBox.shrink();
    String figure(_MerchantTotals? totals) => totals == null
        ? '—'
        : '${formatCents(totals.cents)}\n${totals.charges}×';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('By merchant', style: EText.cardTitle),
        ELayout.vSpace.xs,
        ComparedFigures(
          figures: [
            for (final String merchant in merchants.take(_previewCount))
              ComparedFigure(
                (later[merchant] ?? earlier[merchant])!.name,
                figure(earlier[merchant]),
                figure(later[merchant]),
              ),
          ],
        ),
        if (merchants.length > _previewCount)
          Text(
            'The $_previewCount largest changes of ${merchants.length} merchants.',
            style: EText.caption,
          ),
      ],
    );
  }
}

class const _MerchantTotals(
  final String name,
  final int cents,
  final int charges,
) {
  /// Keyed by payee, so a bank's changing wording stays one row.
  static Map<String, _MerchantTotals> of(
    CategorySpending spending,
    Map<String, int> lifestyleCents,
  ) {
    final totalsByPayee = <String, _MerchantTotals>{};
    for (final BankTransaction transaction in spending.transactions) {
      final int? cents = lifestyleCents[transaction.id];
      if (cents == null) continue;
      final _MerchantTotals? sofar = totalsByPayee[transaction.payeeKey];
      totalsByPayee[transaction.payeeKey] = _MerchantTotals(
        sofar?.name ?? transaction.payeeName,
        (sofar?.cents ?? 0) + cents,
        (sofar?.charges ?? 0) + (cents > 0 ? 1 : 0),
      );
    }
    return totalsByPayee;
  }
}
