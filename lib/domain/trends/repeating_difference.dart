part of 'spending_comparison.dart';

enum RepeatingDifferenceKind({final String? _label}) {
  added(label: 'New'),
  gone(),
  moreOften(),
  lessOften(),
  biggerEachTime(),
  smallerEachTime();

  String get label =>
      _label ?? '${name[0].toUpperCase()}${_sentence.substring(1)}';

  String get _sentence => name.replaceAllMapped(
    RegExp('[A-Z]'),
    (letter) => ' ${letter[0]!.toLowerCase()}',
  );
}

/// One plain reason the repeating part moved. No [payees] means the category
/// as a whole, when no single payee explains much of it.
class const RepeatingDifference(
  final RepeatingDifferenceKind kind, [
  final List<String> payees = const [],
]) {
  String get caption =>
      payees.isEmpty ? kind.label : '${kind.label}: ${payees.join(', ')}';

  /// Compares charges outside the one-offs, at the basis the change uses.
  /// Names up to two payees that each explain a quarter of [repeatingCents].
  static List<RepeatingDifference> explaining(
    int repeatingCents,
    CategoryChange change,
    ComparisonPeriods periods,
  ) {
    if (repeatingCents == 0) return const [];
    final earlier = _Visits.byPayee(change.earlier, periods);
    final later = _Visits.byPayee(change.later, periods);
    int moved(String payee) =>
        (later[payee]?.cents ?? 0) - (earlier[payee]?.cents ?? 0);
    final List<String> drivers =
        {...earlier.keys, ...later.keys}
            .where(
              (payee) =>
                  moved(payee).sign == repeatingCents.sign &&
                  moved(payee).abs() * 4 >= repeatingCents.abs(),
            )
            .toList()
          ..sort((first, second) {
            final int bySize = moved(second)
                .abs()
                .compareTo(moved(first).abs());
            return bySize != 0 ? bySize : first.compareTo(second);
          });
    final names = <RepeatingDifferenceKind, List<String>>{};
    for (final String payee in drivers.take(2)) {
      final RepeatingDifferenceKind? kind = _Visits.kindOfMove(
        earlier[payee],
        later[payee],
        repeatingCents.sign,
      );
      if (kind == null) continue;
      names
          .putIfAbsent(kind, () => [])
          .add((later[payee] ?? earlier[payee])!.name);
    }
    if (names.isNotEmpty) {
      return [
        for (final MapEntry(key: kind, value: payees) in names.entries)
          RepeatingDifference(kind, payees),
      ];
    }
    final RepeatingDifferenceKind? overall = _Visits.kindOfMove(
      _Visits.total(earlier.values),
      _Visits.total(later.values),
      repeatingCents.sign,
    );
    return [if (overall != null) RepeatingDifference(overall)];
  }
}

/// Charges that are not one-offs, per period or per 365 days.
class const _Visits(final String name, final int cents, final double count) {
  static Map<String, _Visits> byPayee(
    CategorySpending spending,
    ComparisonPeriods periods,
  ) {
    final double scale = periods.usesAnnualRate
        ? 365 / spending.period.days
        : 1;
    final visits = <String, _Visits>{};
    for (final BankTransaction transaction in spending.transactions) {
      if (!transaction.isOutflow || spending.isOneOff(transaction)) continue;
      final _Visits? sofar = visits[transaction.payeeKey];
      visits[transaction.payeeKey] = _Visits(
        sofar?.name ?? transaction.payeeName,
        (sofar?.cents ?? 0) - (transaction.amountCents * scale).round(),
        (sofar?.count ?? 0) + scale,
      );
    }
    return visits;
  }

  static _Visits? total(Iterable<_Visits> visits) => visits.isEmpty
      ? null
      : visits.reduce(
          (sum, next) =>
              _Visits('', sum.cents + next.cents, sum.count + next.count),
        );

  /// Null when the charges moved against [direction]: principal or refunds,
  /// not these, account for the change.
  static RepeatingDifferenceKind? kindOfMove(
    _Visits? earlier,
    _Visits? later,
    int direction,
  ) {
    if (earlier == null) {
      return later != null && direction > 0
          ? RepeatingDifferenceKind.added
          : null;
    }
    if (later == null) {
      return direction < 0 ? RepeatingDifferenceKind.gone : null;
    }
    if ((later.cents - earlier.cents).sign != direction) return null;
    final double earlierSize = earlier.cents / earlier.count;
    final double fromHowOften = (later.count - earlier.count) * earlierSize;
    final double fromSize =
        (later.cents / later.count - earlierSize) * later.count;
    if (fromHowOften * direction >= fromSize * direction) {
      return direction > 0
          ? RepeatingDifferenceKind.moreOften
          : RepeatingDifferenceKind.lessOften;
    }
    return direction > 0
        ? RepeatingDifferenceKind.biggerEachTime
        : RepeatingDifferenceKind.smallerEachTime;
  }
}
