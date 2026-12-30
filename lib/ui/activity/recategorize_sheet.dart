import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/recategorize_form.dart';

/// Modal wrapper around [RecategorizeForm] for narrow / non-split layouts.
class const RecategorizeSheet({required final BankTransaction transaction})
    extends StatelessWidget {
  /// Returns the assigned category id, or null if dismissed / note-only save.
  static Future<String?> show(
    BuildContext context, {
    required WidgetRef ref,
    required BankTransaction transaction,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => RecategorizeSheet(transaction: transaction),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ESheetPanel(
      child: RecategorizeForm(
        transaction: transaction,
        onCompleted: (categoryId) => Navigator.of(context).pop(categoryId),
      ),
    );
  }
}
