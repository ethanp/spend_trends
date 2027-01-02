import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/roth_conversion_comparison.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Two lines of tax by age, with the gap shaded red where moving to Roth pays
/// more and green where it pays less. By age, not date, and through negative
/// values, neither of which [EChart] draws.
class const RothTaxByAgeChart({super.key, required final RothTradeoff tradeoff})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _TaxByAgePainter(tradeoff));
}

/// Whether moving to Roth costs or saves tax over a stretch of ages.
enum _TaxGap({
  required final String label,
  required final Color color,
  required final double fillAlpha,
}) {
  payMore(label: 'Pay more', color: EColors.danger, fillAlpha: 0.28),
  payLess(label: 'Pay less', color: EColors.success, fillAlpha: 0.2),
}

class _TaxByAgePainter(final RothTradeoff tradeoff) extends CustomPainter {
  static const _ageLabelsHeight = 22.0;
  static const _tickLabelGap = 6.0;
  static const _yearsBetweenAgeLabels = 10;
  static const _tickCount = 4;

  /// Dollars shown top to bottom at least, so a plan with no tax still has an
  /// axis.
  static const _smallestRange = 1000.0;

  /// Room above and below the lines, as a share of their range.
  static const _headroomShare = 0.05;

  late final List<int> _ages = tradeoff.leaving.taxesByAge.keys.toList();
  late final List<double> _leavingTaxes = _ages.mapL(
    (age) => tradeoff.leaving.taxesByAge[age]!,
  );
  late final List<double> _movingTaxes = _ages.mapL(
    (age) => tradeoff.moving.taxesByAge[age]!,
  );

  late double _left;
  late double _right;
  late double _bottom;
  late double _lowest;
  late double _highest;

  double _x(double yearIndex) => _ages.length < 2
      ? (_left + _right) / 2
      : _left + yearIndex / (_ages.length - 1) * (_right - _left);

  double _y(double dollars) =>
      _bottom - (dollars - _lowest) / (_highest - _lowest) * _bottom;

  @override
  void paint(Canvas canvas, Size size) {
    if (_ages.isEmpty) return;
    final allTaxes = [0.0, ..._leavingTaxes, ..._movingTaxes];
    final double dearest = allTaxes.reduce(math.max);
    final double cheapest = allTaxes.reduce(math.min);
    final double headroom =
        math.max(_smallestRange, dearest - cheapest) * _headroomShare;
    _lowest = cheapest - headroom;
    _highest = math.max(dearest, cheapest + _smallestRange) + headroom;
    final List<double> ticks = _ticksInRange();
    final List<TextPainter> tickLabels = ticks.mapL(
      (tick) => _laidOut(_tickCaption(tick), EChartAxis.tickLabel),
    );
    _left =
        tickLabels.map((label) => label.width).reduce(math.max) + _tickLabelGap;
    _right = size.width;
    _bottom = size.height - _ageLabelsHeight;

    for (final (index, tick) in ticks.indexed) {
      canvas.drawLine(
        Offset(_left, _y(tick)),
        Offset(_right, _y(tick)),
        Paint()..color = tick == 0 ? EColors.textMuted : EColors.border,
      );
      final TextPainter label = tickLabels[index];
      label.paint(
        canvas,
        Offset(
          _left - _tickLabelGap - label.width,
          math.max(0, _y(tick) - label.height / 2),
        ),
      );
    }
    _paintAgeLabels(canvas, size);
    _shadeGaps(canvas);
    _strokeTaxes(canvas, _leavingTaxes, AccountTaxTreatment.traditional.color);
    _strokeTaxes(canvas, _movingTaxes, AccountTaxTreatment.roth.color);
    _labelWidestGaps(canvas);
  }

  /// Round dollar amounts within the data's range, zero always among them.
  List<double> _ticksInRange() {
    final double step = ((_highest - _lowest) / _tickCount).niceNumber(
      round: true,
    );
    return [
      for (
        var tick = (_lowest / step).ceil();
        tick <= (_highest / step).floor();
        tick++
      )
        tick * step,
    ];
  }

  String _tickCaption(double dollars) {
    final String amount = formatCentsWholeDollars(
      (dollars.abs() * 100).round(),
    );
    return dollars < 0 ? '−$amount' : amount;
  }

  /// Every ten years from the first age that is a multiple of five.
  void _paintAgeLabels(Canvas canvas, Size size) {
    for (
      var age = (_ages.first / 5).ceil() * 5;
      age <= _ages.last;
      age += _yearsBetweenAgeLabels
    ) {
      final TextPainter label = _laidOut('$age', EChartAxis.tickLabel);
      label.paint(
        canvas,
        Offset(
          (_x((age - _ages.first).toDouble()) - label.width / 2).clamp(
            _left,
            _right - label.width,
          ),
          size.height - label.height,
        ),
      );
    }
  }

  void _strokeTaxes(Canvas canvas, List<double> taxes, Color color) {
    final path = Path()..moveTo(_x(0), _y(taxes.first));
    for (final (index, dollars) in taxes.indexed.skip(1)) {
      path.lineTo(_x(index.toDouble()), _y(dollars));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.5,
    );
  }

  double _extraTaxAt(int index) => _movingTaxes[index] - _leavingTaxes[index];

  /// Shades year by year, splitting a year at the point where the lines cross
  /// so neither color spills past it.
  void _shadeGaps(Canvas canvas) {
    final pathByGap = {for (final gap in _TaxGap.values) gap: Path()};
    for (var index = 0; index < _ages.length - 1; index++) {
      final double extraNow = _extraTaxAt(index);
      final double extraNext = _extraTaxAt(index + 1);
      final bool crosses = extraNow * extraNext < 0;
      final double crossing = crosses ? extraNow / (extraNow - extraNext) : 1;
      _addBetweenLines(
        pathByGap[extraNow + (crosses ? 0 : extraNext) > 0
            ? _TaxGap.payMore
            : _TaxGap.payLess]!,
        index,
        from: 0,
        to: crossing,
      );
      if (!crosses) continue;
      _addBetweenLines(
        pathByGap[extraNext > 0 ? _TaxGap.payMore : _TaxGap.payLess]!,
        index,
        from: crossing,
        to: 1,
      );
    }
    for (final MapEntry(key: gap, value: path) in pathByGap.entries) {
      canvas.drawPath(
        path,
        Paint()..color = gap.color.withValues(alpha: gap.fillAlpha),
      );
    }
  }

  /// The area between the lines from [from] to [to], fractions of the year
  /// after [index].
  void _addBetweenLines(
    Path path,
    int index, {
    required double from,
    required double to,
  }) {
    Offset pointOn(List<double> taxes, double fraction) => Offset(
      _x(index + fraction),
      _y(taxes[index] + (taxes[index + 1] - taxes[index]) * fraction),
    );
    path.addPolygon([
      pointOn(_leavingTaxes, from),
      pointOn(_leavingTaxes, to),
      pointOn(_movingTaxes, to),
      pointOn(_movingTaxes, from),
    ], true);
  }

  /// Names the largest stretch of each color: inside it when the words fit
  /// between the lines, otherwise just above them. A name that would cover
  /// the other one is left out, as the color already says it.
  void _labelWidestGaps(Canvas canvas) {
    final placed = <Rect>[];
    for (final gap in _TaxGap.values) {
      final _AgeStretch? stretch = _largestStretch(gap);
      if (stretch == null) continue;
      final TextPainter label = _laidOut(
        gap.label,
        EText.caption.inChartFont.copyWith(
          color: gap.color,
          fontWeight: FontWeight.w700,
        ),
      );
      final Rect spot = _spotFor(label, stretch);
      if (placed.any(spot.overlaps)) continue;
      placed.add(spot);
      label.paint(canvas, spot.topLeft);
    }
  }

  _AgeStretch? _largestStretch(_TaxGap gap) {
    _AgeStretch? largest;
    _AgeStretch? open;
    for (var index = 0; index < _ages.length; index++) {
      final double extra = _extraTaxAt(index);
      final bool isInGap = gap == _TaxGap.payMore ? extra > 1 : extra < -1;
      if (!isInGap) {
        open = null;
        continue;
      }
      open = _AgeStretch(
        firstIndex: open?.firstIndex ?? index,
        lastIndex: index,
        dollars: (open?.dollars ?? 0) + extra.abs(),
      );
      if (largest == null || open.dollars > largest.dollars) largest = open;
    }
    return largest;
  }

  Rect _spotFor(TextPainter label, _AgeStretch stretch) {
    final double labelLeft =
        (_x((stretch.firstIndex + stretch.lastIndex) / 2) - label.width / 2)
            .clamp(_left, math.max(_left, _right - label.width));
    var topLine = double.infinity;
    var innerTop = 0.0;
    var innerBottom = double.infinity;
    for (var index = 0; index < _ages.length; index++) {
      final double x = _x(index.toDouble());
      final double yearWidth = (_right - _left) / _ages.length;
      if (x < labelLeft - yearWidth ||
          x > labelLeft + label.width + yearWidth) {
        continue;
      }
      final double leavingY = _y(_leavingTaxes[index]);
      final double movingY = _y(_movingTaxes[index]);
      topLine = math.min(topLine, math.min(leavingY, movingY));
      innerTop = math.max(innerTop, math.min(leavingY, movingY));
      innerBottom = math.min(innerBottom, math.max(leavingY, movingY));
    }
    final bool fitsInside = innerBottom - innerTop >= label.height + 4;
    final double labelTop = fitsInside
        ? (innerTop + innerBottom - label.height) / 2
        : math.max(0, topLine - label.height - 4);
    return Offset(labelLeft, labelTop) & label.size;
  }

  TextPainter _laidOut(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(_TaxByAgePainter oldDelegate) =>
      !identical(tradeoff, oldDelegate.tradeoff);
}

/// Consecutive years, by index, where moving to Roth differs the same way.
class const _AgeStretch({
  required final int firstIndex,
  required final int lastIndex,

  /// The tax difference summed over the stretch.
  required final double dollars,
});
