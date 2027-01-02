import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/amazon_orders/amazon_order_read.dart';
import 'package:finances/ui/amazon_orders/amazon_order_reading_provider.dart';
import 'package:finances/ui/amazon_orders/amazon_orders_reminder.dart';
import 'package:finances/ui/widgets/help_tooltip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// On Banks: when Amazon orders were last read, or what to do to read them.
class const WholeFoodsOrdersSection() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Text('Whole Foods orders', style: EText.sectionTitle),
          ELayout.hSpace.xs,
          const HelpTooltip(
            message:
                'A Chrome extension reads your Amazon orders once a day. Each '
                'bank pull matches the Whole Foods ones to their Amazon '
                'charges and puts those in Groceries.',
          ),
        ],
      ),
      ELayout.vSpace.sm,
      ref
          .watch(amazonOrderReadingProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => Text(' ', style: EText.caption),
            error: (error, _) => SelectableText(
              '$error',
              style: EText.caption.copyWith(color: EColors.danger),
            ),
            data: _readingStatus,
          ),
    ],
  );

  Widget _readingStatus(AmazonOrderReading reading) {
    if (reading.reasonToRunExtension != null) {
      return const AmazonOrdersReminder();
    }
    return Text(
      'Read from Amazon '
      '${reading.latestRead!.finishedAt.relativeTimeAgo()}',
      style: EText.caption,
    );
  }
}
