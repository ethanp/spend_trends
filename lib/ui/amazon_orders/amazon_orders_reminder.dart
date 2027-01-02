import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/amazon_orders/amazon_order_read.dart';
import 'package:finances/ui/amazon_orders/amazon_order_reading_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Asks to run the Chrome extension that reads Amazon orders. Takes no space
/// while the daily read works.
class const AmazonOrdersReminder({
  final EdgeInsetsGeometry margin = EdgeInsets.zero,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AmazonOrderReading? reading = ref
        .watch(amazonOrderReadingProvider)
        .value;
    final String? reason = reading?.reasonToRunExtension;
    if (reason == null) return const SizedBox.shrink();
    final DateTime? lastGoodReadAt = reading!.latestGoodRead?.finishedAt;
    final String lastRead = lastGoodReadAt == null
        ? ''
        : ' · last read ${DateFormat.MMMd().format(lastGoodReadAt)}';
    return ESurface(
      kind: ESurfaceKind.tinted,
      accent: EColors.warning,
      margin: margin,
      padding: const EdgeInsets.symmetric(
        horizontal: ELayout.spaceMd,
        vertical: ELayout.spaceSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          Text(
            '$reason$lastRead',
            style: EText.body.medium.copyWith(color: EColors.warning),
          ),
          Text(reading.howToRunExtension, style: EText.caption),
        ],
      ),
    );
  }
}
