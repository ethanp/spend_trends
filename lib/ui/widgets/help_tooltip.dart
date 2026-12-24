import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Compact (?) control that shows [message] on hover or click.
class const HelpTooltip({required final String message})
    extends StatefulWidget {
  @override
  State<HelpTooltip> createState() => _HelpTooltipState();
}

class _HelpTooltipState() extends State<HelpTooltip> {
  final GlobalKey<TooltipState> _tooltipKey = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) {
    // Tooltip's own tap trigger ignores mouse clicks (a click only dismisses
    // it), so the click is handled here.
    return Tooltip(
      key: _tooltipKey,
      message: widget.message,
      constraints: const BoxConstraints(maxWidth: 320),
      waitDuration: const Duration(milliseconds: 250),
      showDuration: const Duration(seconds: 30),
      triggerMode: TooltipTriggerMode.manual,
      child: MouseRegion(
        cursor: SystemMouseCursors.help,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _tooltipKey.currentState?.ensureTooltipVisible(),
          child: const Icon(
            Icons.help_outline,
            size: 14,
            color: EColors.textMuted,
          ),
        ),
      ),
    );
  }
}
