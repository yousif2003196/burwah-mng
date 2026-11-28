import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/admin/domain/entities/admin_request.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_request_widgets.dart';

/// Bottom sheet with every field of an admin [request].
Future<void> showAdminRequestDetailsSheet(
  BuildContext context,
  AdminRequest request,
) {
  final statusLabel = switch (request.status) {
    AdminRequestStatus.pending =>
      adminText(context, ar: 'بانتظار قرارك', en: 'Awaiting your decision'),
    AdminRequestStatus.approved =>
      adminText(context, ar: 'معتمد', en: 'Approved'),
    AdminRequestStatus.frozen =>
      adminText(context, ar: 'مجمّد', en: 'Frozen'),
    AdminRequestStatus.rejected =>
      adminText(context, ar: 'مرفوض', en: 'Rejected'),
  };
  final rows = <(String, String)>[
    (adminText(context, ar: 'النوع', en: 'Type'), adminKindLabel(context, request.kind)),
    (adminText(context, ar: 'الحالة', en: 'Status'), statusLabel),
    (adminText(context, ar: 'المرجع', en: 'Reference'), request.refId),
    (adminText(context, ar: 'الجهة المرسلة', en: 'Sender'),
        adminText(context, ar: request.fromAr, en: request.fromEn)),
    if (request.sourceAccount.isNotEmpty)
      (adminText(context, ar: 'الحساب المُحيل', en: 'Originating account'),
          request.sourceAccount),
    if (request.amount != null)
      (adminText(context, ar: 'المبلغ', en: 'Amount'),
          request.amount!.toStringAsFixed(2)),
    (adminText(context, ar: 'تاريخ الإرسال', en: 'Submitted'),
        _fmtDate(request.createdAt)),
    if (request.deadline != null)
      (adminText(context, ar: 'مهلة القرار', en: 'Decision deadline'),
          _fmtDate(request.deadline!)),
    if (request.priority == AdminRequestPriority.critical)
      (adminText(context, ar: 'الأولوية', en: 'Priority'),
          adminText(context, ar: 'حرجة', en: 'Critical')),
    if (request.requestedAction.isNotEmpty)
      (adminText(context, ar: 'الإجراء المطلوب عند الاعتماد', en: 'Action on approval'),
          _actionLabel(context, request.requestedAction)),
    if (request.targetRef.isNotEmpty)
      (adminText(context, ar: 'الهدف', en: 'Target'), request.targetRef),
    if (!request.isPending && request.decidedAt != null)
      (adminText(context, ar: 'تاريخ القرار', en: 'Decided'),
          _fmtDate(request.decidedAt!)),
    if (!request.isPending && request.decisionNote.isNotEmpty)
      (adminText(context, ar: 'ملاحظة القرار', en: 'Decision note'),
          request.decisionNote),
  ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          Text(
            adminText(sheetContext,
                ar: request.titleAr, en: request.titleEn),
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.ink),
          ),
          const SizedBox(height: 12),
          ScrollFx(child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              adminText(sheetContext,
                  ar: request.detailsAr, en: request.detailsEn),
              style: const TextStyle(fontSize: 12.5, height: 1.6),
            ),
          )),
          const SizedBox(height: 14),
          for (final row in rows) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(
                    row.$1,
                    style: TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    row.$2,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
          ],
        ],
      ),
    ),
  );
}

String _fmtDate(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}/${two(t.month)}/${two(t.day)}  ${two(t.hour)}:${two(t.minute)}';
}

String _actionLabel(BuildContext context, String action) {
  final parts = action.split(':');
  final amount = parts.length > 1 ? parts[1] : '';
  return switch (parts.first) {
    'liftAdBlock' => adminText(context,
        ar: 'فك حظر إعلانات التاجر', en: 'Lift the merchant ad block'),
    'suspendMerchant' =>
      adminText(context, ar: 'إيقاف التاجر', en: 'Suspend the merchant'),
    'compensateMerchant' => adminText(context,
        ar: 'تعويض التاجر $amount', en: 'Compensate the merchant $amount'),
    'refundCustomer' => adminText(context,
        ar: 'استرداد للعميل $amount', en: 'Refund the customer $amount'),
    _ => action,
  };
}
