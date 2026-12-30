import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_kind.dart';
import 'package:finances/domain/categories/cash_flow_breakdown.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/accounts/owned_asset.dart';
import 'package:finances/domain/accounts/owned_asset_kind.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/transactions/transaction.dart';

/// Where the retirement starts, read from live data (dollars, today).
///
/// Home value and mortgage balance are today's; the home life event supplies
/// the loan's terms and carrying costs (last year's Housing spend can include
/// a home since sold). Non-housing lifestyle spending (excluded spending out),
/// take-home, and payroll contributions (401(k), HSA) are the last 365 days.
class const RetirementStartingPoint({
  required final DateTime today,
  required final Map<AccountTaxTreatment, double> balanceByTreatment,

  /// Summed over accounts whose [Account.taxBasisCents] is known.
  final Map<AccountTaxTreatment, double> taxBasisByTreatment = const {},

  /// Balances whose tax basis is unknown; the retirement assumes a share.
  final Map<AccountTaxTreatment, double>? balanceWithoutTaxBasisByTreatment,
  required final Map<String, AccountTaxTreatment> treatmentByAccountId,
  required final double homeValue,
  required final double mortgageBalance,
  required final double takeHomeAnnual,
  required final double nonHousingSpendingAnnual,

  /// Signed contributions to the live 365-day baseline. Null is uncategorized.
  final Map<String?, int> nonHousingCentsByCategoryId = const {},
  required final double payrollContributionsAnnual,
}) {
  /// Loans smaller than this are stale leftovers (a paid-off loan's last
  /// balance), not a mortgage.
  static const _minimumMortgageDollars = 10000;

  factory from({
    required DateTime today,
    required List<Account> accounts,
    required List<OwnedAssetWithValuations> ownedAssets,
    required List<BankTransaction> transactions,
    required List<SpendCategory> categories,
  }) {
    final liveAccounts = [
      for (final account in accounts)
        if (account.countsTowardNetWorth) account,
    ];
    final treatmentByAccountId = {
      for (final account in liveAccounts) account.id: account.taxTreatment,
    };
    final balanceByTreatment = {
      for (final treatment in AccountTaxTreatment.values) treatment: 0.0,
    };
    final taxBasisByTreatment = {...balanceByTreatment};
    final balanceWithoutTaxBasisByTreatment = {...balanceByTreatment};
    for (final account in liveAccounts) {
      final treatment = treatmentByAccountId[account.id]!;
      final double balance = account.balanceCents / 100;
      balanceByTreatment[treatment] = balanceByTreatment[treatment]! + balance;
      if (account.taxBasisCents case final int basisCents) {
        taxBasisByTreatment[treatment] =
            taxBasisByTreatment[treatment]! + basisCents / 100;
      } else {
        balanceWithoutTaxBasisByTreatment[treatment] =
            balanceWithoutTaxBasisByTreatment[treatment]! + balance;
      }
    }

    final mortgages = [
      for (final account in liveAccounts)
        if (account.kind == AccountKind.loans &&
            -account.balanceCents / 100 >= _minimumMortgageDollars)
          account,
    ];
    final CalendarDay lastDay = today.calendarDay;
    final CalendarDay firstDay = lastDay.plusDays(-364);
    final cashFlowBreakdown = CashFlowBreakdown(
      categories: categories,
      accounts: accounts,
    );
    var takeHomeCents = 0;
    final nonHousingCentsByCategoryId = <String?, int>{};
    var payrollContributionCents = 0;
    for (final transaction in transactions) {
      if (transaction.postedDay.isBefore(firstDay) ||
          transaction.postedDay.isAfter(lastDay)) {
        continue;
      }
      final contribution = cashFlowBreakdown.contributionOf(transaction);
      takeHomeCents += contribution.takeHomeCents;
      payrollContributionCents += contribution.payrollContributionCents;
      if (contribution.lifestyleSpendingCents != 0 &&
          !SpecialCategory.isHousingId(transaction.categoryId)) {
        nonHousingCentsByCategoryId.update(
          transaction.categoryId,
          (cents) => cents + contribution.lifestyleSpendingCents,
          ifAbsent: () => contribution.lifestyleSpendingCents,
        );
      }
    }

    return RetirementStartingPoint(
      today: today.startOfDay,
      balanceByTreatment: balanceByTreatment,
      taxBasisByTreatment: taxBasisByTreatment,
      balanceWithoutTaxBasisByTreatment: balanceWithoutTaxBasisByTreatment,
      treatmentByAccountId: treatmentByAccountId,
      homeValue: [
        for (final ownedAsset in ownedAssets)
          if (ownedAsset.asset.kind == OwnedAssetKind.home &&
              !ownedAsset.asset.isSoldAsOf(today.calendarDay))
            ownedAsset.currentValueCents / 100,
      ].fold(0.0, (total, value) => total + value),
      mortgageBalance: mortgages.fold(
        0.0,
        (total, account) => total - account.balanceCents / 100,
      ),
      takeHomeAnnual: takeHomeCents / 100,
      nonHousingSpendingAnnual:
          nonHousingCentsByCategoryId.values.fold<int>(
            0,
            (sum, cents) => sum + cents,
          ) /
          100,
      nonHousingCentsByCategoryId: Map.unmodifiable(
        nonHousingCentsByCategoryId,
      ),
      payrollContributionsAnnual: payrollContributionCents / 100,
    );
  }

  /// These balances and homes with [other]'s take-home, payroll
  /// contributions, and spending.
  RetirementStartingPoint withFlowsOf(RetirementStartingPoint other) =>
      RetirementStartingPoint(
        today: today,
        balanceByTreatment: balanceByTreatment,
        taxBasisByTreatment: taxBasisByTreatment,
        balanceWithoutTaxBasisByTreatment: balanceWithoutTaxBasisByTreatment,
        treatmentByAccountId: treatmentByAccountId,
        homeValue: homeValue,
        mortgageBalance: mortgageBalance,
        takeHomeAnnual: other.takeHomeAnnual,
        nonHousingSpendingAnnual: other.nonHousingSpendingAnnual,
        nonHousingCentsByCategoryId: other.nonHousingCentsByCategoryId,
        payrollContributionsAnnual: other.payrollContributionsAnnual,
      );

  double balanceFor(AccountTaxTreatment treatment) =>
      balanceByTreatment[treatment] ?? 0;

  /// Recorded basis, plus [assumedBasisPercent] of balances with none.
  double taxBasisFor(
    AccountTaxTreatment treatment, {
    required int assumedBasisPercent,
  }) =>
      (taxBasisByTreatment[treatment] ?? 0) +
      balanceWithoutTaxBasisFor(treatment) * assumedBasisPercent / 100;

  /// Every balance counts as unknown when no account basis was read.
  double balanceWithoutTaxBasisFor(AccountTaxTreatment treatment) =>
      balanceWithoutTaxBasisByTreatment == null
      ? balanceFor(treatment)
      : balanceWithoutTaxBasisByTreatment![treatment] ?? 0;
}
