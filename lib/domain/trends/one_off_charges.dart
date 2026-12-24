part of 'spending_comparison.dart';

/// Which of one category's charges are one-offs: unusually large for the
/// category, with nothing regular about them. Judged against all history, so
/// a yearly bill can point to last year's.
///
/// Large is three times the category's median charge, held between $200 and
/// $1,000: small charges are never one-offs, and a category that only holds
/// big ones can still have them. Refunds are judged by the same size.
///
/// A large charge is still regular when any of these holds. The two that go
/// by payee skip bank text that names none, such as a check:
/// - its payee charged in three or more months and this is no more than
///   three times that payee's median (a summer electric bill);
/// - charges within 5% of it, from any payee, fall in three or more months
///   around it (a mortgage that changes servicer keeps its size);
/// - charges within 10% of it, from any payee, come once a year for three
///   years, with no other charge that size between them (dues collected
///   under a new name);
/// - its payee charged within 15% of it 11 to 13 months before or after.
class _OneOffCharges._(final Set<String> transactionIds) {
  static const _leastCents = 20000;
  static const _alwaysLargeCents = 100000;

  factory among(List<_Charge> categoryCharges) {
    final List<int> costs = [
      for (final charge in categoryCharges)
        if (charge.cents > 0) charge.cents,
    ];
    if (categoryCharges.isEmpty) return _OneOffCharges._(const {});
    final int largeCents = costs.isEmpty
        ? _alwaysLargeCents
        : (_median(costs) * 3).clamp(_leastCents, _alwaysLargeCents);
    final Map<String, List<_Charge>> byPayee = {};
    for (final charge in categoryCharges) {
      byPayee.putIfAbsent(charge.payeeKey, () => []).add(charge);
    }
    return _OneOffCharges._({
      for (final charge in categoryCharges)
        if (charge.cents.abs() >= largeCents &&
            !_recursMonthly(charge, categoryCharges) &&
            !_recursYearlyAtItsSize(charge, categoryCharges) &&
            (charge.namesNoPayee ||
                !_isUsualForPayee(charge, byPayee[charge.payeeKey]!) &&
                    !_payeeRecursYearly(charge, byPayee[charge.payeeKey]!)))
          charge.transactionId,
    });
  }

  static bool _isUsualForPayee(_Charge charge, List<_Charge> payeeCharges) {
    final List<_Charge> sameSign = payeeCharges
        .where((other) => other.cents.sign == charge.cents.sign)
        .toList();
    return sameSign.map((other) => other.monthNumber).toSet().length >= 3 &&
        charge.cents.abs() <=
            3 * _median([for (final other in sameSign) other.cents.abs()]);
  }

  static bool _recursMonthly(_Charge charge, List<_Charge> categoryCharges) =>
      {
        for (final other in categoryCharges)
          if ((other.monthNumber - charge.monthNumber).abs() <= 3 &&
              (other.cents - charge.cents).abs() <= charge.cents.abs() * 0.05)
            other.monthNumber,
      }.length >=
      3;

  /// Three in a row, not two: among many purchases, two of a size a year apart
  /// are often chance. Consecutive among all charges of the size, so a busy
  /// price range never looks yearly.
  static bool _recursYearlyAtItsSize(
    _Charge charge,
    List<_Charge> categoryCharges,
  ) {
    final List<int> months = [
      for (final other in categoryCharges)
        if (other.cents.sign == charge.cents.sign &&
            (other.cents - charge.cents).abs() <= charge.cents.abs() * 0.1)
          other.monthNumber,
    ]..sort();
    for (var first = 0; first + 2 < months.length; first++) {
      if (months.sublist(first, first + 3).contains(charge.monthNumber) &&
          _isAboutAYear(months[first + 1] - months[first]) &&
          _isAboutAYear(months[first + 2] - months[first + 1])) {
        return true;
      }
    }
    return false;
  }

  static bool _payeeRecursYearly(_Charge charge, List<_Charge> payeeCharges) =>
      payeeCharges.any((other) {
        return _isAboutAYear((other.monthNumber - charge.monthNumber).abs()) &&
            (other.cents - charge.cents).abs() <= charge.cents.abs() * 0.15;
      });

  static bool _isAboutAYear(int months) => months >= 11 && months <= 13;

  static int _median(List<int> cents) {
    final List<int> sorted = [...cents]..sort();
    return sorted[sorted.length ~/ 2];
  }
}

/// A transaction's signed contribution to its category's lifestyle costs.
class const _Charge({
  required final String transactionId,
  required final String payeeKey,
  required final bool namesNoPayee,
  required final int monthNumber,
  required final int cents,
});
