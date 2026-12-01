import 'package:flutter/material.dart';

import 'package:barwah_app/features/admin/domain/entities/admin_request.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';

/// Asks for the (required) reason of a freeze/reject decision on [request].
/// Returns null when cancelled.
Future<String?> askAdminDecisionNote(
  BuildContext context,
  AdminRequest request,
  AdminRequestStatus status,
) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      String? error;
      return StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: Text(request.kind == AdminRequestKind.escalation
              ? (status == AdminRequestStatus.rejected
                  ? adminText(dialogContext,
                      ar: 'مبررات تأييد القرار الأصلي',
                      en: 'Reasons for upholding the original decision')
                  : adminText(dialogContext,
                      ar: 'سبب الإعادة للدراسة (إلزامي)',
                      en: 'Reason for returning for study (required)'))
              : status == AdminRequestStatus.rejected
                  ? adminText(dialogContext, ar: 'سبب الرفض', en: 'Rejection reason')
                  : adminText(dialogContext, ar: 'سبب التجميد', en: 'Freeze reason')),
          content: TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            autofocus: true,
            decoration: InputDecoration(
              hintText: adminText(dialogContext,
                  ar: 'اكتب المبرر ليصل للجهة المرسلة',
                  en: 'Write the reason for the sender'),
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty) {
                  setState(() => error = adminText(dialogContext,
                      ar: 'المبرر مطلوب', en: 'A reason is required'));
                  return;
                }
                Navigator.pop(dialogContext, text);
              },
              child: Text(adminText(dialogContext, ar: 'تأكيد', en: 'Confirm')),
            ),
          ],
        ),
      );
    },
  );
}

/// Confirms unfreezing a request. Returns true when confirmed.
Future<bool?> confirmAdminUnfreeze(BuildContext context) => showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(adminText(dialogContext,
            ar: 'فك تجميد الطلب', en: 'Unfreeze the request')),
        content: Text(adminText(dialogContext,
            ar: 'سيعود الطلب إلى قائمة القرارات لتعتمده أو ترفضه أو تجمّده من جديد، وسيُبلَّغ المرسل.',
            en: 'The request returns to your decision queue to approve, reject or freeze again, and the sender is notified.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(adminText(dialogContext, ar: 'فك التجميد', en: 'Unfreeze')),
          ),
        ],
      ),
    );
