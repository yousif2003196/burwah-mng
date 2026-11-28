import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_audit_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_parts.dart';

class SupervisorProfileMyActivity extends StatelessWidget {
  const SupervisorProfileMyActivity({super.key, 
    required this.l10n,
    required this.activityLoading,
    required this.myActivity,
    required this.activityFailed,
    required this.loadMyActivity,
    required this.openPage,
    required this.isWasalny,
  });

  final AppLocalizations l10n;
  final bool activityLoading;
  final List<ProductSupervisorAuditEntry> myActivity;
  final bool activityFailed;
  final Future<void> Function() loadMyActivity;
  final void Function(Widget) openPage;
  final bool isWasalny;

  @override
  Widget build(BuildContext context) {
    final ar = l10n.localeName.startsWith('ar');
    Widget body;
    if (activityLoading && myActivity.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (activityFailed && myActivity.isEmpty) {
      body = TextButton.icon(
        onPressed: loadMyActivity,
        icon: const MotionIcon(Icons.refresh),
        label: Text(ar ? 'تعذر تحميل النشاط، اضغط للمحاولة' : 'Could not load activity, tap to retry'),
      );
    } else if (myActivity.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          ar ? 'لا توجد إجراءات مسجلة لك بعد.' : 'No recorded actions yet.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      );
    } else {
      body = Column(
        children: [
          for (final e in myActivity)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MotionIcon(Icons.circle, size: 7, color: AppColors.info),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          supervisorProfileActivityLabel(e.actionKey, l10n),
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (e.subject.isNotEmpty)
                          Text(
                            e.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    DateFormat('MM/dd HH:mm').format(e.occurredAt.toLocal()),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 9),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: supervisorProfileCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              // Wasalny supervisor: only their own log, from the server.
              onPressed: () => openPage(ProductSupervisorAuditScreen(
                actionKeyPrefix: isWasalny ? 'used_' : null,
              )),
              child: Text(
                ar ? 'عرض السجل كامل' : 'View full log',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String supervisorProfileActivityLabel(String key, AppLocalizations l10n) {
  final ar = l10n.localeName.startsWith('ar');
  String t(String a, String e) => ar ? a : e;
  return switch (key) {
    'product_approved' => t('اعتماد إعلان', 'Ad approved'),
    'product_rejected' => t('رفض إعلان', 'Ad rejected'),
    'product_suspended' => t('تعليق إعلان', 'Ad suspended'),
    'product_returned' => t('إعادة إعلان للمراجعة', 'Ad returned to review'),
    'promotion_approved' => t('قبول باقة ترويج', 'Promotion approved'),
    'promotion_rejected' => t('رفض باقة ترويج', 'Promotion rejected'),
    'promotion_suspended' => t('تعليق باقة ترويج', 'Promotion suspended'),
    'complaint_closed' => t('إغلاق شكوى', 'Complaint closed'),
    'wallet_withdrawal_requested' =>
      t('طلب سحب من المحفظة', 'Withdrawal requested'),
    'profile_field_availability_changed' =>
      t('تغيير إتاحة الحقول', 'Field availability changed'),
    'profile_urgent_notifications_changed' =>
      t('تغيير إشعارات الطوارئ', 'Urgent notifications changed'),
    _ => t('إجراء', 'Action'),
  };
}
