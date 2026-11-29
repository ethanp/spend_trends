import 'assumption_benchmark_cards.dart';

abstract final class RetirementMarketBenchmarks() {
  static const realReturn = AssumptionBenchmarks(
    baseline: AssumptionBenchmark(
      summary: 'Assumes stock-heavy growth after inflation.',
      headline: 'What a 6% real return buys you',
      paragraphs: [
        'A real return measures how much more you can buy after prices change. A '
            'nominal return is the change you see on your account statement. If a portfolio '
            'gains 8% in a year when prices rise 3.4%, its purchasing power grows about '
            '4.45%. The calculation divides 1.08 by 1.034 and subtracts one. Spend Trends '
            'takes the real return directly, so inflation has already been accounted for in '
            'this input.',
        'The planner uses 6% as a stock-heavy scenario. At a steady 6% real return, '
            '\$100,000 would grow to about \$321,000 in today’s dollars over 20 years '
            'before contributions, withdrawals, fees, and taxes. Compounding is what makes '
            'the increase much larger than 20 times the first year’s gain. Each year’s '
            'growth builds on the gains from earlier years.',
        'Spend Trends applies the same real rate each year in the projection. Actual '
            'portfolios have years of gains and losses, and their mix of stocks and bonds '
            'affects how they behave. Investor.gov explains how asset allocation changes '
            'the risk you take to pursue a return. Compare the default with the low-return '
            'case to see how much of your projected retirement date depends on the growth '
            'assumption.',
      ],
      sources: [_assetAllocation, _compounding],
    ),
    worst: AssumptionBenchmark(
      summary: 'Tests weak long-term growth in purchasing power.',
      headline: 'A portfolio can grow and still leave little room to spend',
      paragraphs: [
        'The 2% real return case tests a long stretch when investments grow only '
            'modestly after inflation. Spend Trends chose the rate to show the impact of '
            'slow compounding. With \$100,000 invested and no contributions, withdrawals, '
            'fees, or taxes, 20 years at 2% real brings the balance to about \$149,000 in '
            'today’s dollars. The same starting balance grows to about \$321,000 at the 6% '
            'default.',
        'Low growth changes the math on both sides of retirement. While you work, '
            'investment returns do less to build the balance. Once you retire, withdrawals '
            'take a larger share of a balance that grows more slowly. The app uses a steady '
            '2% rate to isolate that effect, so it treats every year as another low-growth '
            'year.',
        'The order of returns also matters in real life. Start with \$100,000 and take '
            '\$10,000 at each year’s end. A 20% loss followed by a 25% gain leaves '
            '\$77,500. Reverse those returns and you finish with \$82,000. Withdrawing '
            'after a loss leaves less invested for the recovery. Compare this card with the '
            'default to gauge sensitivity to long-run returns, and keep that separate '
            'timing risk in mind.',
      ],
      sources: [_compounding, _assetAllocation],
    ),
    best: AssumptionBenchmark(
      summary: 'Tests unusually strong long-term market returns.',
      headline: 'How much does the plan gain from a strong market?',
      paragraphs: [
        'The 9% case assumes unusually strong growth after inflation. It is an '
            'optimistic endpoint chosen by Spend Trends. With inflation at 3.4%, a 9% real '
            'return would require about 12.7% nominal growth for the year. The distinction '
            'matters when you compare this slider with historical market figures, which may '
            'be quoted in nominal dollars.',
        'At 9% real, \$100,000 would grow to about \$560,000 after 20 years in today’s '
            'dollars before withdrawals, contributions, fees, and taxes. Compared with '
            'about \$321,000 at the default, the extra three percentage points compound '
            'into a gap of roughly \$240,000. Stronger growth can shorten the runway to '
            'retirement and leave a larger cushion for future withdrawals.',
        'Use this result to see the upside in the projection. If a retirement date '
            'works here and moves substantially later at 6%, those extra gains are doing a '
            'lot of work. Investor.gov’s return discussion and compound interest calculator '
            'can help you compare the investment assumptions behind the two results.',
      ],
      sources: [_investingReturns, _compounding],
    ),
    lowerIsWorse: true,
  );

  static const inflation = AssumptionBenchmarks(
    baseline: AssumptionBenchmark(
      summary: 'Allows for price growth above the Fed’s goal.',
      headline: 'Why the projection speaks in today’s dollars',
      paragraphs: [
        'The 3.4% default is Spend Trends’ assumption for how quickly prices rise. It '
            'gives the plan a baseline above the Federal Reserve’s 2% longer-run goal. At '
            '3.4% a year, a basket of goods that costs \$100 today would cost about \$195 '
            'in 20 years. You would need the larger dollar amount to buy the same basket.',
        'The app presents spending and balances in today’s purchasing power. A budget '
            'of \$60,000 in today’s dollars means the same standard of living as \$60,000 '
            'buys now. The model uses inflation when translating fixed-dollar amounts, such '
            'as mortgage principal and interest, back into today’s dollars. It uses the '
            'separate real return input for investment growth after inflation.',
        'Your household can experience different price changes from a national index. '
            'The BLS Consumer Price Index tracks a broad basket of consumer purchases. The '
            'Fed defines its target using the personal consumption expenditures price '
            'index. Both provide context for the baseline, and the high- and low-inflation '
            'cards show how different rates change the model’s fixed-dollar items.',
      ],
      sources: [_fedInflationGoal, _consumerPriceIndex],
    ),
    worst: AssumptionBenchmark(
      summary: 'Tests rapid price growth and its trade-offs.',
      headline: 'High inflation can help with old debt and raise taxable gains',
      paragraphs: [
        'The 6% case asks what happens if rapid inflation persists. A \$100 basket '
            'would cost roughly \$321 after 20 years at that rate. Spend Trends keeps '
            'ordinary budget amounts in today’s dollars, so it measures future income and '
            'costs against the same purchasing power. The real return slider continues to '
            'control growth after inflation.',
        'Fixed debt can behave differently from the cost of groceries. A fixed \$1,500 '
            'monthly principal-and-interest payment would represent about \$838 in today’s '
            'purchasing power after 10 years at 6%, while the amount you send the lender '
            'still reads \$1,500. Taxes and insurance included in the mortgage bill can '
            'change, which is why the example isolates the fixed payment.',
        'There is a trade-off in taxable accounts. For a simple example, an asset '
            'bought for \$100 and sold for \$106 after a year of 6% inflation has kept its '
            'purchasing power. It may still have a \$6 taxable gain if its adjusted basis '
            'stayed at \$100. The app models this effect by reducing the purchasing-power '
            'value of taxable cost basis. Compare the changes in both housing payments and '
            'taxes when you read the result.',
      ],
      sources: [_consumerPriceIndex, _mortgagePayments, _capitalGains],
    ),
    best: AssumptionBenchmark(
      summary: 'Uses the Fed’s long-run inflation goal.',
      headline: 'What steady 2% inflation means over a retirement',
      paragraphs: [
        'Spend Trends uses the Federal Reserve’s 2% longer-run inflation goal as its '
            'low-inflation benchmark. The Fed measures the goal using the personal '
            'consumption expenditures price index. Two percent a year still adds up. A '
            'basket that costs \$100 today would cost about \$149 in 20 years if that rate '
            'held throughout.',
        'Steady low inflation means fewer future dollars are needed to buy the same '
            'things. Fixed payments also lose purchasing power more slowly. A \$1,500 '
            'principal-and-interest mortgage payment would feel like about \$1,231 in '
            'today’s dollars in 10 years at 2% inflation, compared with about \$1,074 at '
            'the app’s 3.4% default. How much that matters depends on whether you still '
            'carry fixed debt in retirement.',
        'For taxable investments, lower inflation also means less erosion of cost basis '
            'when the model expresses it in today’s dollars. This scenario tests steady '
            'price growth at the Fed’s goal. Read it with the real return slider held '
            'constant to see which differences come from inflation itself.',
      ],
      sources: [_fedInflationGoal, _mortgagePayments, _capitalGains],
    ),
  );

  static const _investingReturns = BenchmarkSource(
    'SEC Investor.gov · Investing and returns',
    'https://www.investor.gov/introduction-investing',
  );
  static const _assetAllocation = BenchmarkSource(
    'SEC Investor.gov · Asset allocation and risk',
    'https://www.investor.gov/introduction-investing/getting-started/asset-allocation',
  );
  static const _compounding = BenchmarkSource(
    'SEC Investor.gov · Compound interest calculator',
    'https://www.investor.gov/financial-tools-calculators/calculators/compound-interest-calculator',
  );
  static const _fedInflationGoal = BenchmarkSource(
    'Federal Reserve · The 2% inflation goal',
    'https://www.federalreserve.gov/faqs/economy_14400.htm',
  );
  static const _consumerPriceIndex = BenchmarkSource(
    'BLS · How consumer price inflation is measured',
    'https://www.bls.gov/cpi/questions-and-answers.htm',
  );
  static const _mortgagePayments = BenchmarkSource(
    'CFPB · What goes into a mortgage payment',
    'https://www.consumerfinance.gov/ask-cfpb/what-is-the-difference-between-my-principal-and-interest-payment-and-my-total-monthly-payment-en-1941/',
  );
  static const _capitalGains = BenchmarkSource(
    'IRS · Capital gains and cost basis',
    'https://www.irs.gov/taxtopics/tc409',
  );
}
