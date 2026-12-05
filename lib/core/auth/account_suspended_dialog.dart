import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/theme/app_colors.dart';

/// Shows "your account is suspended": who suspended it (traffic manager or
/// head of supervisors) and their name, the message they wrote and how long
/// it lasts. Details come from the server's `account_suspended` response
/// (kept in [AuthSession.suspensionDetails]).
Future<void> showAccountSuspendedDialog(BuildContext context, String message) {
  final details = AuthSession.suspensionDetails;
  AuthSession.suspensionDetails = null;
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  String t(String ar, String en) => arabic ? ar : en;

  final by = '${details?['by'] ?? ''}';
  final byName = '${details?['byName'] ?? ''}'.trim();
  final reason = '${details?['reason'] ?? ''}'.trim();
  final until = DateTime.tryParse('${details?['until'] ?? ''}')?.toLocal();
  final byRole = switch (by) {
    'trafficManager' => t('مدير الحركة', 'Traffic manager'),
    'headOfSupervisors' => t('رئيس المشرفين', 'Head of supervisors'),
    _ => '',
  };
  final duration = until == null
      ? t('لحد ما يتم رفع التعليق', 'Until it is lifted')
      : '${t('لحد', 'Until')} ${until.year}/${until.month}/${until.day} '
          '${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')}';

  Widget row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      );

  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.background,
      icon: Icon(Icons.pause_circle_outline, size: 40, color: AppColors.warningDark),
      title: Text(t('الحساب معلّق', 'Account suspended'), textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (byRole.isNotEmpty)
              row(
                Icons.person_outline,
                t('علّقه', 'Suspended by'),
                byName.isEmpty ? byRole : '$byRole · $byName',
              ),
            if (details != null) row(Icons.schedule, t('المدة', 'Duration'), duration),
            if (reason.isNotEmpty) row(Icons.info_outline, t('السبب', 'Reason'), reason),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Text(
                message,
                style: TextStyle(fontSize: 14, height: 1.7, color: AppColors.ink),
              ),
            ),
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryDark),
            child: Text(t('حسنًا', 'OK')),
          ),
        ),
      ],
    ),
  );
}
