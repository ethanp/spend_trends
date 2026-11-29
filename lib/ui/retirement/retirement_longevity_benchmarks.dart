import 'assumption_benchmark_cards.dart';

abstract final class RetirementLongevityBenchmarks() {
  static const planThroughAge = AssumptionBenchmarks(
    baseline: AssumptionBenchmark(
      summary: 'Builds in a cushion for a long retirement.',
      headline: 'Plan for years beyond average life expectancy',
      paragraphs: [
        'Age 95 is the default year through which Spend Trends checks your retirement '
            'finances. It is a planning horizon chosen to leave room for a long life. Life '
            'expectancy describes the average number of years remaining for a group. '
            'Planning also means thinking about the chance of living well past that '
            'average. A healthy retirement can last much longer than a typical estimate '
            'suggests.',
        'If your final working year is the year you turn 65, the projection tests 30 '
            'retirement years, from 66 through 95. If you stop working at 55, the same '
            'endpoint asks your savings and future income to support 40 years. Spend Trends '
            'checks the intervening years for a shortfall, so running out at 89 matters '
            'even if the plan has other income later.',
        'For two people planning together, think about how long at least one of you may '
            'need income. The Actuaries Longevity Illustrator lets you explore that '
            'probability for a couple as well as for one person. The SSA life table '
            'provides a population reference. Use those resources to choose a horizon that '
            'fits the question you want to test.',
      ],
      sources: [_longevityIllustrator, _lifeTable],
    ),
    worst: AssumptionBenchmark(
      summary: 'Models a shorter life with fewer retirement years.',
      headline: 'Why a shorter life can look easier to fund',
      paragraphs: [
        'Age 80 is the shorter-life scenario. It is the worst outcome for longevity, '
            'even though a shorter retirement is generally easier to fund. Spend Trends '
            'models expenses through age 80 in this case. It checks whether your savings '
            'and income can cover those years, so the result may show an earlier retirement '
            'date than an age-95 plan.',
        'For someone whose last working year is age 65, this case covers 15 retirement '
            'years. Planning through 95 covers 30. If savings need to provide \$25,000 a '
            'year after other income, those extra 15 years represent \$375,000 of '
            'additional withdrawals in today’s dollars before investment growth, taxes, and '
            'changes in expenses. The balances needed upfront depend on how the withdrawals '
            'and returns unfold.',
        'This case helps show how much of the plan is driven by longevity. If the money '
            'lasts through 80 and falls short through 95, look at which later years have a '
            'gap. The SSA life table and the Longevity Illustrator put the chance of '
            'reaching later ages in context and can help you decide how much of that risk '
            'to plan for.',
      ],
      sources: [_lifeTable, _longevityIllustrator],
    ),
    best: AssumptionBenchmark(
      summary: 'Models a long life with more years to fund.',
      headline: 'A longer life is the upside and a bigger funding test',
      paragraphs: [
        'Age 105 is the long-life scenario. Spend Trends chose it to test how the plan '
            'handles an unusually long retirement. More years of life can be a welcome '
            'outcome and still require more from savings. Spending, taxes, and recurring '
            'retirement income continue in the projection through the selected age.',
        'Someone whose last working year is age 55 has 50 retirement years through 105, '
            'compared with 40 through the default age of 95. An extra decade at a \$30,000 '
            'annual gap between spending and other income adds \$300,000 in withdrawals in '
            'today’s dollars before investment growth and taxes. The sequence matters as '
            'well. A portfolio that runs out earlier cannot fund those additional years '
            'from withdrawals.',
        'Use this scenario to see how many additional years the plan can support, and '
            'whether the retirement date moves when you extend the horizon. A long '
            'retirement can also change care and housing needs, so the age test is most '
            'informative when those budgets reflect what you want to plan for. The '
            'Longevity Illustrator shows the range of ages a household might need to '
            'consider.',
      ],
      sources: [_longevityIllustrator, _lifeTable],
    ),
    lowerIsWorse: true,
  );

  static const _longevityIllustrator = BenchmarkSource(
    'Actuaries Longevity Illustrator',
    'https://www.longevityillustrator.org/',
  );
  static const _lifeTable = BenchmarkSource(
    'SSA · Actuarial life table',
    'https://www.ssa.gov/oact/STATS/table4c6.html',
  );
}
