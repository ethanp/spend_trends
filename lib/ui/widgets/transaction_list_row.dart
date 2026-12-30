import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/ui/theme/finance_colors.dart';

/// Transaction row: [leading cells…] | title | amount | [trailing]. A selected
/// row is tinted with the finance accent.
///
/// The default row is its own metal surface with a category color bar. The
/// [inCategoryGroup] row has neither: the card around it carries both.
class const TransactionListRow({
  required final Color? categoryColor,
  required final String title,
  required final int amountCents,
  required final Color amountColor,
  final List<Widget> leadingCells = const [],
  final Widget? trailing,
  final VoidCallback? onActivated,
  final bool selected = false,
}) extends StatelessWidget {
  const new inCategoryGroup({
    required String title,
    required int amountCents,
    required Color amountColor,
    List<Widget> leadingCells = const [],
    Widget? trailing,
    VoidCallback? onActivated,
    bool selected = false,
  }) : this(
         categoryColor: null,
         title: title,
         amountCents: amountCents,
         amountColor: amountColor,
         leadingCells: leadingCells,
         trailing: trailing,
         onActivated: onActivated,
         selected: selected,
       );

  @override
  Widget build(BuildContext context) {
    final Color? barColor = categoryColor;
    if (barColor == null) return _groupedRow();
    return ESurface(
      kind: selected ? ESurfaceKind.tinted : ESurfaceKind.row,
      accent: selected ? FinanceColors.accentPrimary : null,
      onActivated: onActivated,
      borderRadius: ELayout.borderRadiusMd,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 5, child: ColoredBox(color: barColor)),
            Expanded(child: _cells()),
          ],
        ),
      ),
    );
  }

  Widget _groupedRow() {
    return Material(
      color: selected
          ? FinanceColors.accentPrimary.withValues(alpha: 0.16)
          : Colors.transparent,
      child: InkWell(onTap: onActivated, child: _cells()),
    );
  }

  Widget _cells() {
    return Padding(
      padding: const EdgeInsets.all(ELayout.spaceMd),
      child: Row(
        children: [
          for (final cell in leadingCells) ...[cell, ELayout.hSpace.sm],
          Expanded(child: _title()),
          ELayout.hSpace.md,
          _amount(),
          if (trailing != null) ...[ELayout.hSpace.sm, trailing!],
        ],
      ),
    );
  }

  Widget _title() {
    return Text(
      title,
      style: EText.body.medium.copyWith(
        fontWeight: FontWeight.w600,
        color: EColors.textPrimary,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _amount() {
    return Text(
      formatCents(amountCents),
      style: EText.body.medium.copyWith(
        fontWeight: FontWeight.w600,
        color: amountColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      maxLines: 1,
    );
  }
}
