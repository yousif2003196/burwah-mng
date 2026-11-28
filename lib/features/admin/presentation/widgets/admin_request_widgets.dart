import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_request_store.dart';
import 'package:barwah_app/features/admin/domain/entities/admin_request.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_request_details_sheet.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_request_dialogs.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_pin_dialog.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// Loads the admin requests and rebuilds on any change to the store.
class AdminRequestsBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, List<AdminRequest> requests)
      builder;

  const AdminRequestsBuilder({super.key, required this.builder});

  @override
  State<AdminRequestsBuilder> createState() => _AdminRequestsBuilderState();
}

class _AdminRequestsBuilderState extends State<AdminRequestsBuilder> {
  final _store = AdminRequestStore();
  List<AdminRequest> _requests = const [];

  @override
  void initState() {
    super.initState();
    AdminRequestStore.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AdminRequestStore.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await _store.getAll();
      if (!mounted) return;
      setState(() => _requests = items);
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'admin requests',
      ));
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _requests);
}

String adminKindLabel(BuildContext context, AdminRequestKind kind) =>
    switch (kind) {
      AdminRequestKind.expense =>
        adminText(context, ar: 'مصروف', en: 'Expense'),
      AdminRequestKind.bankLink =>
        adminText(context, ar: 'ربط بنكي', en: 'Bank link'),
      AdminRequestKind.withdrawal =>
        adminText(context, ar: 'سحب', en: 'Withdrawal'),
      AdminRequestKind.subscription =>
        adminText(context, ar: 'اشتراك', en: 'Subscription'),
      AdminRequestKind.deletion =>
        adminText(context, ar: 'حذف مشرف', en: 'Supervisor deletion'),
      AdminRequestKind.escalation =>
        adminText(context, ar: 'تصعيد', en: 'Escalation'),
    };

/// A request card sent to the admin, with the decision buttons (approve /
/// freeze / reject).
class AdminRequestCard extends StatelessWidget {
  final AdminRequest request;

  const AdminRequestCard({super.key, required this.request});

  Future<void> _decide(
    BuildContext context,
    AdminRequestStatus status,
  ) async {
    if (status == AdminRequestStatus.approved) {
      final confirmed = await confirmAdminPin(
        context,
        reasonAr: 'اعتماد هذا الطلب إجراء حساس ويتطلب تأكيد الهوية.',
        reasonEn: 'Approving this request is sensitive and needs identity confirmation.',
      );
      if (!confirmed || !context.mounted) return;
    }
    String note = '';
    if (status != AdminRequestStatus.approved) {
      final reason = await askAdminDecisionNote(context, request, status);
      if (reason == null || !context.mounted) return;
      note = reason;
    }
    try {
      await AdminRequestStore().decide(request.id, status, note);
      if (!context.mounted) return;
      AppSnackBar.showSuccess(
        context,
        adminText(context,
            ar: 'تم تسجيل القرار وإشعار الجهة المرسلة',
            en: 'Decision recorded and the sender notified'),
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'admin decision',
      ));
      if (!context.mounted) return;
      AppSnackBar.showError(
        context,
        adminText(context,
            ar: 'تعذر حفظ القرار. حاول مرة أخرى.',
            en: 'Could not save the decision. Try again.'),
      );
    }
  }

  Future<void> _unfreeze(BuildContext context) async {
    final confirmed = await confirmAdminUnfreeze(context);
    if (confirmed != true || !context.mounted) return;
    try {
      await AdminRequestStore().unfreeze(request.id);
      if (!context.mounted) return;
      AppSnackBar.showSuccess(
        context,
        adminText(context,
            ar: 'تم فك التجميد وأُعيد الطلب لقائمة القرارات',
            en: 'Unfrozen; the request is back in your queue'),
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'admin unfreeze',
      ));
      if (!context.mounted) return;
      AppSnackBar.showError(
        context,
        adminText(context,
            ar: 'تعذر فك التجميد. حاول مرة أخرى.',
            en: 'Could not unfreeze. Try again.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final decided = !request.isPending;
    final statusTone = switch (request.status) {
      AdminRequestStatus.pending => AdminTone.warning,
      AdminRequestStatus.approved => AdminTone.success,
      AdminRequestStatus.frozen => AdminTone.info,
      AdminRequestStatus.rejected => AdminTone.danger,
    };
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
    return AdminCard(
      borderColor: decided ? null : AppColors.warningBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdminChip(label: statusLabel, tone: statusTone),
              const SizedBox(width: 6),
              AdminChip(
                  label: adminKindLabel(context, request.kind),
                  tone: AdminTone.neutral),
              if (request.isTopPriority) ...[
                const SizedBox(width: 6),
                AdminChip(
                    label: request.isOverdue
                        ? adminText(context, ar: 'تجاوز المهلة', en: 'Overdue')
                        : adminText(context, ar: 'أولوية قصوى', en: 'Top priority'),
                    tone: AdminTone.danger),
              ],
              const Spacer(),
              Flexible(
                child: Text(
                  request.refId,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: 10, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            adminText(context, ar: request.titleAr, en: request.titleEn),
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.ink),
          ),
          const SizedBox(height: 3),
          Text(
            adminText(context, ar: request.fromAr, en: request.fromEn),
            style:
                TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
          ),
          if (request.isPending && request.deadline != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                MotionIcon(Icons.timer_outlined,
                    size: 14, color: AppColors.dangerDark),
                const SizedBox(width: 4),
                Text(
                  _remainingLabel(context, request.deadline!),
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.dangerDark),
                ),
              ],
            ),
          ],
          if (request.requestedActionLabel.$1.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                MotionIcon(Icons.bolt_rounded,
                    size: 14, color: AppColors.warningDark),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    adminText(context,
                        ar: 'عند الاعتماد يُنفَّذ: ${request.requestedActionLabel.$1}',
                        en: 'On approval: ${request.requestedActionLabel.$2}'),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.warningDark),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              adminText(context, ar: request.detailsAr, en: request.detailsEn),
              style: const TextStyle(fontSize: 11.5, height: 1.5),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => showAdminRequestDetailsSheet(context, request),
                  icon: const MotionIcon(Icons.visibility_outlined, size: 15),
                  label: Text(adminText(context,
                      ar: 'عرض التفاصيل', en: 'View details')),
                ),
                TextButton.icon(
              onPressed: () => AccountConversationsScreen.openDirectConversation(
                context: context,
                firstAccountId: 'admin',
                otherAccountId: request.origin,
                requestId: request.refId,
                initialMessage: '',
              ),
              icon: const MotionIcon(Icons.chat_bubble_outline, size: 15),
              label: Text(adminText(context,
                  ar: 'مراسلة المرسل', en: 'Message the sender')),
            ),
              ],
            ),
          ),
          if (decided && request.decisionNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${adminText(context, ar: 'ملاحظة القرار', en: 'Decision note')}: ${request.decisionNote}',
              style: TextStyle(
                  fontSize: 10.5, color: AppColors.textSecondary),
            ),
          ],
          if (request.status == AdminRequestStatus.frozen) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: AdminPrimaryButton(
                label: adminText(context,
                    ar: 'فك التجميد وإعادة للقرار', en: 'Unfreeze and reopen'),
                color: AppColors.info,
                outlined: true,
                onPressed: () => _unfreeze(context),
              ),
            ),
          ],
          if (request.isPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: AdminPrimaryButton(
                    label: request.kind == AdminRequestKind.escalation
                        ? adminText(context, ar: 'قبول التصعيد', en: 'Accept')
                        : adminText(context, ar: 'اعتماد', en: 'Approve'),
                    color: AppColors.successDark,
                    onPressed: () =>
                        _decide(context, AdminRequestStatus.approved),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: AdminPrimaryButton(
                    label: request.kind == AdminRequestKind.escalation
                        ? adminText(context, ar: 'إعادة للدراسة', en: 'Return')
                        : adminText(context, ar: 'تجميد', en: 'Freeze'),
                    color: AppColors.info,
                    outlined: true,
                    onPressed: () =>
                        _decide(context, AdminRequestStatus.frozen),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: AdminPrimaryButton(
                    label: request.kind == AdminRequestKind.escalation
                        ? adminText(context, ar: 'تأييد الأصلي', en: 'Uphold')
                        : adminText(context, ar: 'رفض', en: 'Reject'),
                    color: AppColors.danger,
                    outlined: true,
                    onPressed: () =>
                        _decide(context, AdminRequestStatus.rejected),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

String _remainingLabel(BuildContext context, DateTime deadline) {
  final left = deadline.difference(DateTime.now());
  if (left.isNegative) {
    return adminText(context, ar: 'تجاوزت مهلة القرار', en: 'Decision deadline passed');
  }
  final h = left.inHours.toString().padLeft(2, '0');
  final m = (left.inMinutes % 60).toString().padLeft(2, '0');
  return adminText(context, ar: 'متبقي $h:$m ساعة', en: '$h:$m h left');
}

/// A list of admin request cards with spacing between them.
class AdminRequestList extends StatelessWidget {
  final List<AdminRequest> requests;

  const AdminRequestList({super.key, required this.requests});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final request in requests) ...[
          AdminRequestCard(request: request),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
