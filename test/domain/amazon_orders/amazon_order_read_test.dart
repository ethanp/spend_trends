import 'package:finances/domain/amazon_orders/amazon_order_read.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2027, 1, 10, 12);

  AmazonOrderReading reading(String? outcome, {int daysAgo = 0}) {
    final AmazonOrderRead? latestRead = outcome == null
        ? null
        : AmazonOrderRead(
            finishedAt: now.subtract(Duration(days: daysAgo)),
            outcome: AmazonOrderReadOutcome.fromStorage(outcome),
          );
    return AmazonOrderReading(
      latestRead: latestRead,
      latestGoodRead: null,
      now: now,
    );
  }

  test('asks for the extension only when reading does not work', () {
    expect(reading('read').reasonToRunExtension, isNull);
    expect(reading('read', daysAgo: 3).reasonToRunExtension, isNull);
    expect(
      reading('read', daysAgo: 4).reasonToRunExtension,
      'Amazon orders need reading',
    );
    expect(reading(null).reasonToRunExtension, isNotNull);
  });

  test('every other outcome, an unknown one included, is a failed read', () {
    for (final outcome in [
      'robotCheck',
      'signedOut',
      'pageNotLoaded',
      'pageChanged',
      'ordersMissing',
      'something newer',
    ]) {
      expect(reading(outcome).reasonToRunExtension, isNotNull, reason: outcome);
    }
    expect(
      reading('signedOut').howToRunExtension,
      startsWith('Sign in to Amazon in Chrome'),
    );
    expect(
      reading('robotCheck').howToRunExtension,
      contains('complete the check'),
    );
  });
}
