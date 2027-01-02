import 'package:clock/clock.dart';
import 'package:finances/data/repositories/whole_foods_orders_repository.dart';
import 'package:finances/data/sync/spend_data_changed.dart';
import 'package:finances/domain/amazon_orders/amazon_order_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final amazonOrderReadingProvider = FutureProvider<AmazonOrderReading>((
  ref,
) async {
  ref.watch(spendDataChangedProvider);
  final ordersRepository = await ref.watch(
    wholeFoodsOrdersRepositoryProvider.future,
  );
  return AmazonOrderReading(
    latestRead: await ordersRepository.latestRead(),
    latestGoodRead: await ordersRepository.latestGoodRead(),
    now: clock.now(),
  );
});
