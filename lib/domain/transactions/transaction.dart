import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';

class BankTransaction({
  required final String id,
  required final String accountId,
  required final String externalId,

  /// Epoch milliseconds of the posting instant, as the bank reports it and
  /// the table stores it. While [pending], the purchase instant instead, or
  /// the time of the pull when the bank gives neither. [postedDay] is derived once; building a local
  /// [DateTime] costs microseconds, so nothing here holds one.
  required final int postedAtMillis,
  required final int amountCents,
  required final String rawDescription,
  required final String normalizedMerchant,
  required final bool pending,

  /// Set only by the categorization rule in [categoryRuleId]; null when no
  /// rule matches.
  final String? categoryId,
  final String? categoryRuleId,
  final String? note,
  final String? transactionType,

  /// Copilot's exclude-from-totals flag at import, kept only as provenance
  /// (Activity shows it). Totals follow the category, which comes from
  /// rules; the flag never overrides one.
  final bool excluded = false,
  final String? recurringSeries,

  /// Set only with [categoryId], from its rule's [CategorizationRule.excludesFromLifestyleCosts].
  final bool excludedFromLifestyleCosts = false,

  /// Epoch milliseconds when first written into Budgets (import or sync).
  /// Stable across re-upserts.
  final int? importedAtMillis,
}) {
  /// Transactions before this date are incomplete enough to distort trends.
  static final completeHistoryStart = DateTime(2021, 3, 1);

  /// The local calendar day the transaction posted on.
  final CalendarDay postedDay = CalendarDay.fromLocalMillis(postedAtMillis);

  bool get isUncategorized => categoryId == null;

  /// From a Copilot CSV export, which can list one charge twice under
  /// different ids. The live bank feed and Empower each report a
  /// transaction once under a stable id.
  bool get isCopilotImport => externalId.startsWith('copilot:');

  /// From an Empower history import (`empower:<id>`), which can record the
  /// same contribution the live bank feed later reports.
  bool get isEmpowerImport => externalId.startsWith('empower:');

  /// Reported by the live bank feed, not imported from a file.
  bool get isFromBankFeed => !isCopilotImport && !isEmpowerImport;

  /// Pending, with the purchase date the bank gave. Rows dated by the pull
  /// itself are never earlier than their import: the bank gave no date, or
  /// they were stored before purchase dates were read.
  bool get isHoldDatedByBank =>
      pending &&
      isFromBankFeed &&
      importedAtMillis != null &&
      postedAtMillis < importedAtMillis!;

  /// Whether the bank reports nothing in [reported] that this row lacks.
  bool hasSameBankFieldsAs(BankTransaction reported) =>
      postedAtMillis == reported.postedAtMillis &&
      amountCents == reported.amountCents &&
      rawDescription == reported.rawDescription &&
      normalizedMerchant == reported.normalizedMerchant &&
      pending == reported.pending &&
      transactionType == reported.transactionType &&
      excluded == reported.excluded &&
      recurringSeries == reported.recurringSeries;

  bool get isOutflow => amountCents < 0;

  /// The merchant name to show, falling back to the bank's own text.
  String get merchantLabel =>
      normalizedMerchant.isEmpty ? rawDescription : normalizedMerchant;

  /// Who was paid, without the dates and reference numbers a bank appends:
  /// [merchantLabel] up to its first word holding a digit.
  String get payeeName {
    final String words = merchantLabel
        .split(RegExp(r'[\s*]+'))
        .takeWhile((word) => !word.contains(RegExp(r'\d')))
        .join(' ');
    return words.isEmpty ? merchantLabel : words;
  }

  /// Groups one payee's postings across the bank's wording changes: the first
  /// three words of [payeeName], without a payment processor's prefix, a
  /// company suffix or the masking Xs a bank pads with.
  String get payeeKey {
    final List<String> words = payeeName
        .toUpperCase()
        .replaceAll(RegExp(r'X{4,}'), '')
        .split(' ');
    if (words.length > 1 && _processorPrefixes.contains(words.first)) {
      words.removeAt(0);
    }
    while (words.length > 1 && _companySuffixes.contains(words.last)) {
      words.removeLast();
    }
    return words.take(3).join(' ');
  }

  /// Bank text that says how money moved, not who got it, so two such
  /// postings need not be the same payee.
  bool get namesNoPayee => const [
    'CHECK',
    'DEPOSIT',
    'WITHDRAWAL',
    'INCOMING WIRE',
    'OUTGOING WIRE',
  ].any(payeeKey.startsWith);

  static const _processorPrefixes = {'PAYPAL', 'PP', 'SP'};
  static const _companySuffixes = {'INS', 'INC', 'INC.', 'LLC', 'CO'};

  /// Whether the bank text is one Amazon orders post under, Whole Foods ones
  /// included. Amazon's pharmacy, clinic and Prime post under others.
  bool get isFromAmazonOrder => _amazonOrderText.hasMatch(rawDescription);

  static final _amazonOrderText = RegExp(
    r'^\s*amazon(\.com|\s+mktpl|\s+reta\*)',
    caseSensitive: false,
  );

  bool get isNotedAsWholeFoods =>
      note.trimmedOrEmpty.toLowerCase().contains('whole foods');

  bool get isInflow => amountCents > 0;
  bool get isZeroAmount => amountCents == 0;

  /// Copilot accounts with belongs-to are enrichment only — parent rows win.
  bool isLinkedCopilotEnrichment(Map<String, Account> accounts) {
    final account = accounts[accountId];
    return account != null && account.isCopilot && account.hasParent;
  }
}
