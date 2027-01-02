import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The phone's page of destinations that have no tab of their own. Each card
/// says how its destination stands before it is opened.
class const MoreScreen({required final List<MoreDestinationCard> cards})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: const EAppHeader(
      title: 'More',
      leading: ESyncPhaseIcon(),
      automaticallyImplyLeading: false,
    ),
    body: EPageList(
      children: [
        EReadableMeasure(
          maxWidth: ELayout.contentMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ELayout.spaceMd,
            children: cards,
          ),
        ),
      ],
    ),
  );
}

class const MoreDestinationCard({
  required final IconData icon,
  required final String title,
  required final Widget summary,
  required final VoidCallback onSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ECard(
    kind: ESurfaceKind.row,
    onActivated: onSelected,
    child: Row(
      spacing: ELayout.spaceLg,
      children: [
        Icon(icon, size: 28, color: EColors.accentGlow),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(title, style: EText.cardTitle),
              summary,
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: EColors.textMuted),
      ],
    ),
  );
}
