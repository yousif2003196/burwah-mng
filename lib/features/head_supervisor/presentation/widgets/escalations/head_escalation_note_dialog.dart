import 'package:flutter/material.dart';

/// Asks for a reason/note before running a decision on an escalation. Returns
/// `null` when cancelled.
Future<String?> askHeadEscalationNote(
  BuildContext context, {
  required String title,
  String hint = 'اكتب السبب / الملاحظة',
  String confirmLabel = 'تأكيد',
  int minLength = 1,
  bool required = true,
}) async {
  final controller = TextEditingController();
  try {
    return await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (required && text.length < minLength) return;
              Navigator.of(ctx).pop(text);
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  } finally {
    // Disposed after the dialog's closing animation, which still uses it.
    Future<void>.delayed(const Duration(milliseconds: 600), controller.dispose);
  }
}
