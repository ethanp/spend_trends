import 'package:finances/domain/accounts/account_tax_treatment.dart';

/// Savings by tax type, 529 money, and home equity at one moment.
abstract class const SavingsBalances() {
  double get taxable;
  double get traditional;
  double get roth;

  /// 529 money: pays college, not counted as liquid.
  double get college;
  double get homeEquity;

  double get liquid => taxable + traditional + roth;

  double balanceFor(AccountTaxTreatment treatment) => switch (treatment) {
    AccountTaxTreatment.taxable => taxable,
    AccountTaxTreatment.traditional => traditional,
    AccountTaxTreatment.roth => roth,
    AccountTaxTreatment.college => college,
    AccountTaxTreatment.excluded => 0,
  };
}
