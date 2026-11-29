import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/roth_savings.dart';
import 'package:spend_trends/domain/retirement/taxable_savings.dart';

/// Savings by tax type through one retirement run, today's dollars. Each
/// account knows what it holds and what a move out of it means for tax;
/// when and how much to move is the [YearDrawdown]'s call.
class RetirementSavings({
  required final TaxableSavings taxable,
  required var double traditional,
  required final RothSavings roth,

  /// 529 money: pays college years and never funds retirement.
  required var double college,
}) {
  /// Share of an account's value assumed to be cost where no tax basis is
  /// recorded. These barely move the result, so they are not adjustable.
  static const _assumedTaxableCostPercent = 60;
  static const _assumedRothContributionsPercent = 50;

  /// Today's balances and their recorded tax basis; accounts with none
  /// take the assumed share.
  factory startingFrom(
    RetirementStartingPoint start,
    RetirementAssumptions assumptions,
  ) {
    final double taxableValue = start.balanceFor(AccountTaxTreatment.taxable);
    final double rothBalance = start.balanceFor(AccountTaxTreatment.roth);
    return RetirementSavings(
      taxable: TaxableSavings(
        value: taxableValue,
        cost: start.taxBasisFor(
          AccountTaxTreatment.taxable,
          assumedBasisPercent: _assumedTaxableCostPercent,
        ),
      ),
      traditional: start.balanceFor(AccountTaxTreatment.traditional),
      roth: RothSavings(
        balance: rothBalance,
        contributions: start.taxBasisFor(
          AccountTaxTreatment.roth,
          assumedBasisPercent: _assumedRothContributionsPercent,
        ),
      ),
      college: start.balanceFor(AccountTaxTreatment.college),
    );
  }

  double get liquid => taxable.value + traditional + roth.balance;

  /// Grows every account a year; returns the gains taxable realized.
  double growOneYear({required double realReturn, required double inflation}) {
    traditional += traditional * realReturn;
    college += college * realReturn;
    roth.growOneYear(realReturn: realReturn, inflation: inflation);
    return taxable.growOneYear(realReturn: realReturn, inflation: inflation);
  }

  RetirementSavings copy() => RetirementSavings(
    taxable: taxable.copy(),
    traditional: traditional,
    roth: roth.copy(),
    college: college,
  );
}
