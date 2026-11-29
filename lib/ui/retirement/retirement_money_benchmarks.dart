import 'package:intl/intl.dart';

import 'assumption_benchmark_cards.dart';

abstract final class RetirementMoneyBenchmarks() {
  static const spending = AssumptionBenchmarks(
    baseline: AssumptionBenchmark(
      summary: 'Uses your actual spending over the last 365 days.',
      headline: 'Start with what you actually spend',
      paragraphs: [
        'A retirement budget is easier to judge when it starts with a year of real '
            'spending. Spend Trends totals the last 365 days of categorized lifestyle '
            'transactions and leaves out the Housing category, which the projection handles '
            'separately. This also leaves out spending from categories you excluded from '
            'lifestyle spending. The amount comes from your own transactions.',
        'A full year can catch expenses a typical month misses. Suppose you usually '
            'spend \$4,800 a month outside housing and had another \$6,000 in travel and '
            'car repairs that year. That comes to \$63,600 for the year, equivalent to '
            '\$5,300 a month. The extra \$500 a month is real spending even though the '
            'bills arrived in just a few months.',
        'The model carries the annual amount forward in today’s dollars while you work '
            'and after you retire. Check which costs are likely to recur, which might end '
            'when you stop working, and which could replace them. The BLS tables show how '
            'households divide spending among categories. The CFPB toolkit includes a '
            'spending tracker you can use to review your own budget.',
      ],
      sources: [_householdSpending, _budgetToolkit],
    ),
    worst: AssumptionBenchmark(
      summary: 'Tests a high budget with large recurring expenses.',
      headline: 'What a permanently higher budget costs',
      paragraphs: [
        'The \$150,000 case puts \$12,500 a month of non-housing spending into the '
            'projection. It is the app’s high-spending stress test. Think recurring '
            'commitments such as family support, frequent travel, or expensive '
            'transportation. The useful question is whether that level would persist over '
            'many years.',
        'Say non-housing spending goes from \$90,000 to \$150,000. With income and '
            'other costs held steady, that takes another \$60,000 a year out of cash flow. '
            'While working, there is less left to invest. After retiring, savings may have '
            'to cover the larger gap. The model applies the new annual budget in both '
            'periods and accounts for housing separately.',
        'A single big purchase and a permanent change have very different effects. A '
            '\$30,000 one-time bill costs \$30,000 upfront. Another \$30,000 every year for '
            '20 years adds up to \$600,000 in today’s dollars before investment and tax '
            'effects. Use this case to find out how sensitive the retirement date is to the '
            'costs you expect to repeat. The BLS category breakdown can help you identify '
            'where those costs would show up.',
      ],
      sources: [_householdSpending, _budgetToolkit],
    ),
    best: AssumptionBenchmark(
      summary: 'Tests a lean budget with little discretionary spending.',
      headline: 'Can the lean budget hold up all year?',
      paragraphs: [
        'The \$30,000 scenario leaves \$2,500 a month for non-housing spending. It is '
            'the app’s lean-budget test. It can be useful for seeing how far a deliberate '
            'cut in recurring costs could move your retirement date. Whether it fits '
            'depends on your household and what you include in the budget.',
        'Start with bills that are easy to forget. If car repairs, annual '
            'subscriptions, and other irregular costs total \$3,000 a year, set aside \$250 '
            'a month for them. The remaining \$2,250 has to cover everyday spending such as '
            'groceries, transportation, clothing, and entertainment. Spreading irregular '
            'expenses across the year gives you a more realistic test than using your '
            'quietest month.',
        'Spend Trends applies this smaller budget every year. Housing still has its own '
            'line, and the projection adds modeled costs such as Marketplace coverage '
            'separately. Compare the result with the case based on your own transactions. '
            'If the earlier retirement date depends on the lean number, the difference '
            'shows what that plan asks of your spending. The CFPB tracker can help you '
            'build the budget category by category.',
      ],
      sources: [_budgetToolkit, _householdSpending],
    ),
    formatValue: _annualDollars,
  );

  static const marketplacePremium = AssumptionBenchmarks(
    baseline: AssumptionBenchmark(
      summary: 'Estimates one adult’s Silver premium before credits.',
      headline: 'Budget for health coverage between work and Medicare',
      paragraphs: [
        'If you leave work before 65 and lose employer coverage, a Marketplace plan may '
            'cover the gap. Spend Trends starts with \$500 a month as a placeholder for one '
            'adult at your current age. The model assumes the benchmark Silver plan, the '
            'second-lowest-priced Silver plan available for the relevant household. The '
            'benchmark price is also used to calculate the federal premium tax credit.',
        'At the starting rate, one adult’s premium is \$6,000 a year before tax credits '
            'or age adjustments. As the projection moves forward, it estimates the premium '
            'at your age in each year and accounts for other household members when '
            'modeled. It then estimates a credit based on projected household income and '
            'size. A premium is the recurring price of coverage. Deductibles and other '
            'costs when you get care belong in the broader health budget.',
        'For a local input, look up the benchmark’s full monthly price for one adult at '
            'your current age. A price displayed after savings already reflects a credit, '
            'so giving that figure to the model would count the savings twice. The '
            'Marketplace preview tool explains how to check plans and prices for your ZIP '
            'code.',
      ],
      sources: [_retireeCoverage, _silverBenchmark, _marketplaceQuotes],
    ),
    worst: AssumptionBenchmark(
      summary: 'Tests coverage in a high-premium market.',
      headline: 'Stress-test the full price of early-retirement coverage',
      paragraphs: [
        'The \$1,500 scenario asks how the plan would handle an expensive Marketplace '
            'policy. It is a stress-test input before credits, for one adult at today’s '
            'age. Age and local pricing can push premiums up, and adding people to the '
            'policy raises the household bill. A real quote depends on the plan and where '
            'you live.',
        'At the starting rate, \$1,500 a month is \$18,000 a year. That is \$12,000 '
            'more than the default for one adult before the model adjusts for age or '
            'family. If you retire at 60 and expect to use the Marketplace until 65, the '
            'difference matters for several years of withdrawals. The projection handles '
            'Medicare expenses separately at 65.',
        'The jump in your net cost can be smaller than the jump in the sticker price. '
            'If you qualify for a credit, a higher benchmark can increase that credit. In a '
            'year without a credit, you would feel the full premium increase. Check the '
            'projected years when credit eligibility changes, especially if you expect a '
            'large taxable withdrawal or Roth conversion. HealthCare.gov explains how '
            'household income and size affect savings.',
      ],
      sources: [_premiumFactors, _premiumCredits, _retireeCoverage],
    ),
    best: AssumptionBenchmark(
      summary: 'Tests coverage in a low-premium market.',
      headline: 'A low premium answers one part of the health budget',
      paragraphs: [
        'The \$200 case tests a low Marketplace benchmark before tax credits. That is '
            '\$2,400 a year for one adult at the starting age, before the model estimates '
            'what the same type of plan could cost later. The number is an optimistic input '
            'chosen for the projection. Your ZIP code, age, and available Silver plans '
            'determine your actual benchmark.',
        'Here is why the starting price and the final bill are different. If two plans '
            'for an illustrative household have the same \$2,400 in annual premiums, the '
            'year could still cost \$2,900 with \$500 of out-of-pocket care or \$5,400 with '
            '\$3,000 of care. The premium slider covers the price of insurance. '
            'Deductibles, copays, and coinsurance explain why families with the same '
            'premium can face very different bills.',
        'Use the low scenario to see what cheaper coverage could do for the years '
            'between retiring and Medicare. Check local rates before making it your '
            'baseline, and compare the benchmark Silver price with the plan you would '
            'actually buy. HealthCare.gov’s yearly cost guide explains which charges to '
            'include when you compare plans.',
      ],
      sources: [_marketplaceQuotes, _totalHealthCosts, _silverBenchmark],
    ),
    formatValue: _monthlyDollars,
  );

  static const socialSecurity = AssumptionBenchmarks(
    baseline: AssumptionBenchmark(
      summary: 'Uses the planner’s original age-62 estimate.',
      headline: 'Turn the benefit estimate into a retirement income line',
      paragraphs: [
        'The planner carries forward \$2,561 a month as a placeholder for claiming at '
            '62. Your Social Security benefit depends on your covered earnings and the age '
            'you claim. The Social Security Administration uses your highest 35 years of '
            'earnings under its benefit formula. Stopping work earlier can reduce your '
            'estimate if it leaves fewer earning years or fewer chances to replace '
            'low-earning years.',
        'The default equals \$30,732 a year before tax. If a retired household needs '
            '\$50,000 for the year and has no other income, it would need another \$19,268 '
            'from savings before taxes and other adjustments. Spend Trends counts the '
            'benefit when you are both retired and at least 62. Those conditions matter if '
            'you plan to leave work earlier.',
        'An SSA estimate tied to your own earnings record is the strongest reference '
            'for this field. Look at the age-62 estimate and the future earnings assumed in '
            'it. Compare the earnings assumption with when you expect to stop working. An '
            'estimate calculated for a later claim age answers a different question from '
            'the one modeled here.',
      ],
      sources: [_benefitEstimate, _stopWorking],
    ),
    worst: AssumptionBenchmark(
      summary: 'Tests retiring without Social Security income.',
      headline: 'How much of the plan depends on Social Security?',
      paragraphs: [
        'Setting the benefit to zero is a way to measure how much work Social Security '
            'does in the plan. It removes the income for every modeled year. The \$0 input '
            'is a stress test chosen by Spend Trends. Your own benefit estimate depends on '
            'your earnings record and whether you qualify.',
        'Take a retired household that needs \$60,000 a year and otherwise expects '
            '\$2,000 a month from Social Security. Before taxes and other adjustments, that '
            'benefit leaves \$36,000 to draw from savings. With the benefit set to zero, '
            'the full \$60,000 has to come from savings. The difference repeats for every '
            'year the benefit would have been paid. If you retire at 55, both scenarios '
            'already show zero Social Security before age 62.',
        'Compare this case with the amount shown in your SSA account. A large change in '
            'the retirement date tells you that the plan relies heavily on the benefit '
            'after 62. You can also test a smaller positive benefit to find out how much '
            'income the plan needs. SSA explains how earning credits affects eligibility '
            'and how to read your own estimate.',
      ],
      sources: [_benefitEstimate, _stopWorking],
    ),
    best: AssumptionBenchmark(
      summary: 'Near the SSA’s 2026 maximum at age 62.',
      headline: 'What a near-maximum benefit would change',
      paragraphs: [
        'The SSA lists \$2,969 per month as its 2026 example for a worker claiming at '
            '62 with earnings at the Social Security taxable maximum each year from age 22. '
            'The taxable maximum is the cap on earnings counted for Social Security in a '
            'given year. Spend Trends rounds the published amount down to \$2,950 to fit '
            'the slider’s \$50 increments.',
        'At \$2,950 a month, the projection counts \$35,400 a year in gross benefits '
            'once you are retired and at least 62. That is \$4,668 a year more than the '
            'planner default. For a household otherwise drawing \$40,000 a year from '
            'savings, the increase could bring that draw to about \$35,300 before '
            'accounting for changes in taxes or health insurance credits. Depending on '
            'other income, part of the benefit can be subject to federal income tax.',
        'The published example gives the optimistic endpoint a clear reference. An SSA '
            'estimate for your own earnings record is the better starting point for your '
            'plan. Compare estimates for the age you expect to stop working as well as the '
            'age you expect to claim. Both choices affect how much you could receive.',
      ],
      sources: [_maximumBenefit, _benefitEstimate, _benefitTaxes],
    ),
    lowerIsWorse: true,
    formatValue: _monthlyDollars,
  );

  static const _householdSpending = BenchmarkSource(
    'BLS · Consumer expenditures by category',
    'https://www.bls.gov/opub/reports/consumer-expenditures/2024/home.htm',
  );
  static const _budgetToolkit = BenchmarkSource(
    'CFPB · Spending tracker and cash-flow worksheets',
    'https://www.consumerfinance.gov/consumer-tools/educator-tools/your-money-your-goals/toolkit/',
  );
  static const _retireeCoverage = BenchmarkSource(
    'HealthCare.gov · Health coverage for early retirees',
    'https://www.healthcare.gov/retirees/',
  );
  static const _silverBenchmark = BenchmarkSource(
    'HealthCare.gov · The benchmark Silver plan',
    'https://www.healthcare.gov/glossary/second-lowest-cost-silver-plan-slcsp/',
  );
  static const _marketplaceQuotes = BenchmarkSource(
    'HealthCare.gov · Preview local plans and prices',
    'https://www.healthcare.gov/apply-and-enroll/health-insurance-plans-estimator-overview/',
  );
  static const _premiumFactors = BenchmarkSource(
    'HealthCare.gov · What affects premiums',
    'https://www.healthcare.gov/how-plans-set-your-premiums/',
  );
  static const _premiumCredits = BenchmarkSource(
    'HealthCare.gov · How premium tax credits work',
    'https://www.healthcare.gov/lower-costs/save-on-monthly-premiums/',
  );
  static const _totalHealthCosts = BenchmarkSource(
    'HealthCare.gov · Compare total yearly costs',
    'https://www.healthcare.gov/choose-a-plan/your-total-costs/',
  );
  static const _benefitEstimate = BenchmarkSource(
    'SSA · Get your benefit estimate',
    'https://www.ssa.gov/prepare/get-benefits-estimate',
  );
  static const _stopWorking = BenchmarkSource(
    'SSA · How stopping work affects your benefit',
    'https://www.ssa.gov/benefits/retirement/planner/stopwork.html',
  );
  static const _maximumBenefit = BenchmarkSource(
    'SSA · Maximum benefits by claim age',
    'https://www.ssa.gov/faqs/en/questions/KA-01897.html',
  );
  static const _benefitTaxes = BenchmarkSource(
    'SSA · Federal taxes on Social Security',
    'https://www.ssa.gov/manage-benefits/request-withhold-taxes',
  );

  static final _wholeDollars = NumberFormat.currency(
    symbol: r'$',
    decimalDigits: 0,
  );

  static String _annualDollars(double value) =>
      '${_wholeDollars.format(value)}/yr';

  static String _monthlyDollars(double value) =>
      '${_wholeDollars.format(value)}/mo';
}
