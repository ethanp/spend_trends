import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:url_launcher/link.dart';

class const AssumptionBenchmarks({
  required final AssumptionBenchmark baseline,
  required final AssumptionBenchmark worst,
  required final AssumptionBenchmark best,
  final bool lowerIsWorse = false,
  final String Function(double value)? formatValue,
});

class const AssumptionBenchmark({
  required final String summary,
  required final String headline,
  required final List<String> paragraphs,
  required final List<BenchmarkSource> sources,
});

class const BenchmarkSource(final String label, final String url);

/// The baseline and scenarios at the two ends of a slider's range.
class const AssumptionBenchmarkCards({
  required final String assumptionLabel,
  required final AssumptionBenchmarks benchmarks,
  required final AssumptionSweepRange range,
  required final double? defaultValue,
  required final String Function(double value) caption,
}) extends StatelessWidget {
  static const _sideBySideWidth = 420.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double textScale =
            MediaQuery.textScalerOf(context).scale(12) / 12;
        final bool sideBySide =
            constraints.maxWidth >=
            ELayout.typeSize(_sideBySideWidth) * textScale;
        final List<Widget> cards = _cards(sideBySide: sideBySide);
        if (!sideBySide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ELayout.spaceXs,
            children: cards,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ELayout.spaceXs,
            children: cards.mapL((card) => Expanded(child: card)),
          ),
        );
      },
    );
  }

  List<Widget> _cards({required bool sideBySide}) {
    final String Function(double) format = benchmarks.formatValue ?? caption;
    return [
      _BenchmarkCard(
        scenario: _BenchmarkCase.best,
        value: format(benchmarks.lowerIsWorse ? range.max : range.min),
        benchmark: benchmarks.best,
        assumptionLabel: assumptionLabel,
        sideBySide: sideBySide,
      ),
      if (defaultValue case final double value)
        _BenchmarkCard(
          scenario: _BenchmarkCase.baseline,
          value: format(value),
          benchmark: benchmarks.baseline,
          assumptionLabel: assumptionLabel,
          sideBySide: sideBySide,
        ),
      _BenchmarkCard(
        scenario: _BenchmarkCase.worst,
        value: format(benchmarks.lowerIsWorse ? range.min : range.max),
        benchmark: benchmarks.worst,
        assumptionLabel: assumptionLabel,
        sideBySide: sideBySide,
      ),
    ];
  }
}

enum _BenchmarkCase(final String label) {
  worst('Worst case'),
  baseline('Default'),
  best('Best case');

  Color get color => switch (this) {
    worst => const Color(0xFFEAB1BC),
    baseline => const Color(0xFFBAC9F1),
    best => const Color(0xFF9FD9C9),
  };
}

class const _BenchmarkCard({
  required final _BenchmarkCase scenario,
  required final String value,
  required final AssumptionBenchmark benchmark,
  required final String assumptionLabel,
  required final bool sideBySide,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Find out more',
      child: ESurface(
        kind: ESurfaceKind.tinted,
        accent: Color.lerp(EColors.surfaceInset, scenario.color, 0.34),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        onActivated: () => _showBenchmarkDetails(context),
        child: _caseSummary(),
      ),
    );
  }

  Widget _caseSummary() {
    final arrow = Icon(
      Icons.chevron_right,
      size: 14,
      color: scenario.color.withValues(alpha: 0.8),
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          scenario.label,
          style: TextStyle(
            fontFamily: 'Source Serif 4',
            fontSize: ELayout.typeSize(14.5),
            fontVariations: const [
              FontVariation.opticalSize(16),
              FontVariation.weight(520),
            ],
            height: 1.15,
            color: scenario.color,
          ),
        ),
        Text(
          value,
          style: EText.label.small.semibold.copyWith(
            color: EColors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    final explanation = Text(
      benchmark.summary,
      style: EText.label.small.tertiary.copyWith(
        fontSize: ELayout.typeSize(11.5),
        fontWeight: FontWeight.w400,
        height: 1.35,
      ),
    );
    if (sideBySide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: ELayout.spaceXs,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: heading),
              arrow,
            ],
          ),
          explanation,
        ],
      );
    }
    return Row(
      spacing: ELayout.spaceSm,
      children: [
        Expanded(flex: 4, child: heading),
        Expanded(flex: 7, child: explanation),
        arrow,
      ],
    );
  }

  Future<void> _showBenchmarkDetails(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => _BenchmarkDetailsDialog(
      assumptionLabel: assumptionLabel,
      caseValue: '${scenario.label} · $value',
      benchmark: benchmark,
    ),
  );
}

class const _BenchmarkDetailsDialog({
  required final String assumptionLabel,
  required final String caseValue,
  required final AssumptionBenchmark benchmark,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: EColors.surfaceInset,
      scrollable: true,
      title: Text(assumptionLabel, style: EText.section),
      content: SizedBox(width: 500, child: _article()),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _article() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: ELayout.spaceMd,
    children: [
      Text(caseValue, style: EText.label.medium),
      Text(
        benchmark.headline,
        style: TextStyle(
          fontFamily: 'Source Serif 4',
          fontSize: ELayout.typeSize(22),
          fontVariations: const [FontVariation.weight(550)],
          height: 1.2,
          color: EColors.textPrimary,
        ),
      ),
      for (final paragraph in benchmark.paragraphs)
        Text(paragraph, style: EText.body.small.copyWith(height: 1.55)),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sources and further reading', style: EText.label.medium),
          for (final source in benchmark.sources)
            Link(
              uri: Uri.parse(source.url),
              target: LinkTarget.blank,
              builder: (context, followLink) => TextButton.icon(
                onPressed: followLink,
                icon: const Icon(Icons.open_in_new, size: 14),
                label: Text(source.label, textAlign: TextAlign.start),
              ),
            ),
        ],
      ),
    ],
  );
}
