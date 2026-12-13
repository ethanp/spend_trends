import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:ethan_utils/ethan_utils.dart';

/// Case-insensitive substring match; space-separated terms are ANDed.
///
/// The amount is searchable both as displayed (`-$2,136.25`) and without
/// thousands separators (`-$2136.25`), so `2136` finds a $2,136.25 check.
bool activityMatchesSearch({
  required BankTransaction transaction,
  required String query,
  Account? account,
  SpendCategory? category,
}) {
  final searchTerms = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((term) => term.isNotEmpty);
  if (searchTerms.isEmpty) return true;

  final haystack = [
    transaction.rawDescription,
    transaction.normalizedMerchant,
    account?.displayNameWithInstitution ?? '',
    account?.institutionDisplayName ?? '',
    category?.name ?? 'Uncategorized',
    transaction.note ?? '',
    transaction.transactionType ?? '',
    transaction.recurringSeries ?? '',
    formatCents(transaction.amountCents),
    '${transaction.isOutflow ? '-' : ''}\$${(transaction.amountCents.abs() / 100).toStringAsFixed(2)}',
  ].join('\n').toLowerCase();

  for (final term in searchTerms) {
    if (!haystack.contains(term)) return false;
  }
  return true;
}
