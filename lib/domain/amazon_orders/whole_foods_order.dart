import 'package:ethan_utils/ethan_utils.dart';

/// An Amazon order that is, or may be, from Whole Foods.
class const WholeFoodsOrder({
  /// Amazon's order number.
  required final String id,
  required final CalendarDay orderedDay,

  /// Null while Amazon shows no total, as for a canceled order.
  required final int? totalCents,

  /// Whether Amazon links the order to its Whole Foods store. Otherwise only a
  /// product's name mentions Whole Foods, as on orders from Amazon itself, so
  /// the order is not taken to be one.
  required final bool isFromWholeFoodsStore,

  /// Transactions this order has put its label on. Each is labeled once, so a
  /// label the person takes off stays off.
  final Set<String> labeledTransactionIds = const {},
});
