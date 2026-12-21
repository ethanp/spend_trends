import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';

class const ComparedFigure(
  final String label,
  final String earlier,
  final String later, {
  final String? explanation,
}) {
  factory money(String label, int earlier, int later, {String? explanation}) =>
      ComparedFigure(
        label,
        formatCents(earlier),
        formatCents(later),
        explanation: explanation,
      );
}

class const ComparedFigures({required final List<ComparedFigure> figures})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Table(
    columnWidths: const {
      0: FlexColumnWidth(1.4),
      1: FlexColumnWidth(1),
      2: FlexColumnWidth(1),
    },
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    border: const TableBorder(
      horizontalInside: BorderSide(color: EColors.border),
    ),
    children: [
      TableRow(
        children: [
          const SizedBox.shrink(),
          Text('Earlier', textAlign: TextAlign.right, style: EText.caption),
          Text('Later', textAlign: TextAlign.right, style: EText.caption),
        ],
      ),
      for (final ComparedFigure figure in figures) _figureRow(figure),
    ],
  );

  TableRow _figureRow(ComparedFigure figure) => TableRow(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: ELayout.spaceSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(figure.label, style: EText.body.small),
            if (figure.explanation case final String explanation)
              Text(explanation, style: EText.caption),
          ],
        ),
      ),
      _amount(figure.earlier),
      _amount(figure.later),
    ],
  );

  Widget _amount(String amount) => Padding(
    padding: const EdgeInsets.only(left: ELayout.spaceXs),
    child: Text(
      amount,
      textAlign: TextAlign.right,
      style: EText.body.small.copyWith(
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
