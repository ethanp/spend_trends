/// How one reading of the Amazon order list ended.
enum AmazonOrderReadOutcome({
  required final String statement,

  final String howToRunExtension =
      'Press Read now in the Whole Foods orders extension in Chrome.',
}) {
  read(statement: 'Every order was read'),

  /// The extension then opens Amazon only when the person presses Read now.
  robotCheck(
    statement: 'Amazon robot check',
    howToRunExtension:
        'Open your Amazon orders in Chrome and complete the check, then press '
        'Read now in the extension.',
  ),
  signedOut(
    statement: 'Amazon needs sign-in',
    howToRunExtension:
        'Sign in to Amazon in Chrome, then press Read now in the extension.',
  ),
  pageNotLoaded(statement: 'Amazon did not load'),
  pageChanged(statement: 'Amazon’s order page changed'),
  ordersMissing(statement: 'Some Amazon orders could not be read');

  /// An outcome this version does not know is a failure, never a good read.
  static AmazonOrderReadOutcome fromStorage(String stored) =>
      values.asNameMap()[stored] ?? pageChanged;
}

class const AmazonOrderRead({
  required final DateTime finishedAt,
  required final AmazonOrderReadOutcome outcome,
});

/// Whether the daily reading of Amazon orders works, and what to do if not.
class const AmazonOrderReading({
  required final AmazonOrderRead? latestRead,
  required final AmazonOrderRead? latestGoodRead,
  required final DateTime now,
}) {
  /// Chrome reads daily while it is open, so a weekend without is ordinary.
  static const _longestWithoutRead = Duration(days: 3);

  /// Why the person has to run the extension; null while reading works.
  String? get reasonToRunExtension {
    final AmazonOrderReadOutcome? outcome = latestRead?.outcome;
    if (outcome == null) return 'Amazon orders not read yet';
    if (outcome != AmazonOrderReadOutcome.read) return outcome.statement;
    final bool isOverdue =
        now.difference(latestRead!.finishedAt) > _longestWithoutRead;
    return isOverdue ? 'Amazon orders need reading' : null;
  }

  String get howToRunExtension =>
      (latestRead?.outcome ?? AmazonOrderReadOutcome.read).howToRunExtension;
}
