import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// Control over the supervisor's sign-in account: active sessions, change
/// password, end sessions.
class SupervisorAccountControlCard extends StatelessWidget {
  final HeadSupervisorAccountInfo? info;
  final bool loading;
  final bool failed;
  final bool busy;
  final VoidCallback onResetPassword;
  final VoidCallback onEndSessions;

  const SupervisorAccountControlCard({super.key, 
    required this.info,
    required this.loading,
    required this.failed,
    required this.busy,
    required this.onResetPassword,
    required this.onEndSessions,
  });

  static String _date(DateTime? value) {
    // The server returns 0001-01-01 when the date isn't recorded.
    if (value == null || value.year < 2000) return 'غير مسجّل';
    final local = value.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final data = info;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceHighlight),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          MotionIcon(Icons.admin_panel_settings_outlined, size: 18, color: AppColors.infoDark),
          const SizedBox(width: 6),
          Expanded(
            child: Text(headSupervisorText(context, arabic: 'حساب الدخول', english: 'Login account'),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
          ),
          if (data != null && data.deletionPending)
            SupervisorDetailsChip(text: headSupervisorText(context, arabic: 'طلب حذف عند الأدمن', english: 'Deletion pending'), color: AppColors.dangerDark),
        ]),
        const SizedBox(height: 10),
        if (loading)
          const LinearProgressIndicator()
        else if (failed || data == null)
          Text(headSupervisorText(context, arabic: 'تعذر تحميل بيانات الحساب من السيرفر.', english: 'Could not load the account from the server.'),
              textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: AppColors.textSecondary))
        else ...[
          SupervisorDetailsInfoRow(label: headSupervisorText(context, arabic: 'الحالة', english: 'Status'),
              value: data.frozen
                  ? headSupervisorText(context, arabic: 'معلّق', english: 'Suspended')
                  : headSupervisorText(context, arabic: 'نشط', english: 'Active')),
          SupervisorDetailsInfoRow(label: headSupervisorText(context, arabic: 'الأجهزة المسجّل دخولها', english: 'Signed-in devices'), value: '${data.activeSessions}'),
          SupervisorDetailsInfoRow(label: headSupervisorText(context, arabic: 'آخر نشاط', english: 'Last activity'), value: _date(data.lastActivity)),
          SupervisorDetailsInfoRow(label: headSupervisorText(context, arabic: 'آخر تغيير لكلمة المرور', english: 'Last password change'), value: _date(data.lastPasswordChange)),
          SupervisorDetailsInfoRow(label: headSupervisorText(context, arabic: 'تاريخ الإنشاء', english: 'Created'), value: _date(data.createdAt)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: busy ? null : onEndSessions,
            icon: const MotionIcon(Icons.logout, size: 16),
            label: Text(headSupervisorText(context, arabic: 'إنهاء الجلسات', english: 'End sessions'), style: const TextStyle(fontSize: 11)),
          )),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: busy ? null : onResetPassword,
            icon: const MotionIcon(Icons.password, size: 16),
            label: Text(headSupervisorText(context, arabic: 'كلمة مرور جديدة', english: 'New password'), style: const TextStyle(fontSize: 11)),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryDark),
          )),
        ]),
      ]),
    );
  }
}

class SupervisorDetailsInfoRow extends StatelessWidget {
  final String label;
  final String value;
  const SupervisorDetailsInfoRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.surfaceHighlight))),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          Text(value, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.ink)),
        ]),
      );
}

class SupervisorDetailsChip extends StatelessWidget {
  final String text;
  final Color color;
  const SupervisorDetailsChip({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
      );
}

String supervisorShortDateTime(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
}

/// The head of supervisors' actions on the account from inside the supervisor's
/// page.
class SupervisorActionsCard extends StatelessWidget {
  final bool suspended;
  final bool deletionPending;
  final bool busy;
  final HeadSupervisorAccountInfo? info;
  final VoidCallback? onToggleSuspension;
  final VoidCallback? onEditPermissions;
  final VoidCallback? onMessage;
  final VoidCallback? onRequestDeletion;

  const SupervisorActionsCard({super.key, 
    required this.suspended,
    required this.deletionPending,
    required this.busy,
    required this.onToggleSuspension,
    required this.onEditPermissions,
    required this.onMessage,
    required this.onRequestDeletion,
    this.info,
  });

  @override
  Widget build(BuildContext context) {
    final hasActions = onToggleSuspension != null ||
        onEditPermissions != null ||
        onMessage != null ||
        onRequestDeletion != null;
    final permissions = info != null && info!.handlesAds;
    if (!hasActions && !permissions) return const SizedBox.shrink();
    Widget action(IconData icon, String ar, String en, VoidCallback? onTap, {Color? color}) {
      final tint = onTap == null ? AppColors.textMuted : (color ?? AppColors.infoDark);
      return Expanded(
        child: OutlinedButton(
          onPressed: busy ? null : onTap,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            foregroundColor: tint,
            side: BorderSide(color: AppColors.cardBorder),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            MotionIcon(icon, size: 20, color: tint),
            const SizedBox(height: 4),
            Text(headSupervisorText(context, arabic: ar, english: en),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
    }

    Widget permission(bool allowed, String ar, String en) => SupervisorDetailsChip(
          text: '${allowed ? '✓' : '✕'} ${headSupervisorText(context, arabic: ar, english: en)}',
          color: allowed ? AppColors.successDark : AppColors.dangerDark,
        );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (hasActions)
          Row(children: [
            action(
              suspended ? Icons.play_circle_outline : Icons.pause_circle_outline,
              suspended ? 'تفعيل' : 'تعليق',
              suspended ? 'Reactivate' : 'Suspend',
              onToggleSuspension,
              color: suspended ? AppColors.successDark : AppColors.warningDark,
            ),
            const SizedBox(width: 6),
            action(Icons.admin_panel_settings_outlined, 'الصلاحيات', 'Access', onEditPermissions),
            const SizedBox(width: 6),
            action(Icons.forward_to_inbox_outlined, 'توجيه', 'Direct',
                suspended || deletionPending ? null : onMessage,
                color: AppColors.ink),
            const SizedBox(width: 6),
            action(
              Icons.delete_outline,
              deletionPending ? 'مرفوع' : 'حذف',
              deletionPending ? 'Requested' : 'Delete',
              deletionPending ? null : onRequestDeletion,
              color: AppColors.dangerDark,
            ),
          ]),
        if (permissions) ...[
          if (hasActions) const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            permission(info!.canReviewAds, 'مراجعة الإعلانات', 'Review ads'),
            permission(info!.canHideAds, 'إخفاء الإعلانات', 'Hide ads'),
          ]),
        ],
      ]),
    );
  }
}

/// Ad permissions and the suspension state as they are on the server.
class SupervisorAccessStateCard extends StatelessWidget {
  final HeadSupervisorAccountInfo info;
  const SupervisorAccessStateCard({super.key, required this.info});

  @override
  Widget build(BuildContext context) {
    final reasonAt = info.suspensionNote.indexOf('السبب:');
    final reason = reasonAt >= 0
        ? info.suspensionNote.substring(reasonAt + 'السبب:'.length).trim()
        : info.suspensionNote;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.warningBorder)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MotionIcon(Icons.pause_circle_outline, size: 20, color: AppColors.warningDark),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                info.suspendedUntil == null
                    ? headSupervisorText(context, arabic: 'معلّق لحين انتهاء التحقيق (لازم يتفك يدويًا)', english: 'Suspended until the investigation ends (manual reactivation)')
                    : headSupervisorText(context,
                        arabic: 'معلّق حتى ${supervisorShortDateTime(info.suspendedUntil)} ويرجع نشط تلقائيًا',
                        english: 'Suspended until ${supervisorShortDateTime(info.suspendedUntil)}, then reactivated automatically'),
                style: TextStyle(fontSize: 12.5, height: 1.5, fontWeight: FontWeight.w700, color: AppColors.warningDark)),
            if (reason.isNotEmpty)
              Text(headSupervisorText(context, arabic: 'السبب: $reason', english: 'Reason: $reason'),
                  style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}

/// The supervisor's real performance indicators from the server.
class SupervisorPerformanceCard extends StatelessWidget {
  final HeadSupervisorAccountInfo info;
  const SupervisorPerformanceCard({super.key, required this.info});

  @override
  Widget build(BuildContext context) {
    final none = headSupervisorText(context, arabic: 'لا يوجد بعد', english: 'None yet');
    final avg = info.avgReviewMinutes;
    final avgText = avg == null
        ? none
        : avg >= 60
            ? headSupervisorText(context, arabic: '${(avg / 60).toStringAsFixed(1)} ساعة', english: '${(avg / 60).toStringAsFixed(1)} h')
            : headSupervisorText(context, arabic: '${avg.round()} دقيقة', english: '${avg.round()} min');
    final tiles = <(String, String, String, IconData)>[
      ('${info.decisionsLast7Days}', 'قرارات آخر 7 أيام', 'Decisions, last 7 days', Icons.today_outlined),
      ('${info.decisionsLast30Days}', 'قرارات آخر 30 يوم', 'Decisions, last 30 days', Icons.calendar_month_outlined),
      (avgText, 'متوسط وقت المراجعة', 'Avg. review time', Icons.timer_outlined),
      if (info.handlesAds)
        (info.approvalRate == null ? none : '${info.approvalRate}%', 'نسبة القبول', 'Approval rate', Icons.thumb_up_alt_outlined),
    ];
    Widget tile((String, String, String, IconData) t) {
      final empty = t.$1 == none;
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CountText(t.$1,
                  style: TextStyle(
                      fontSize: empty ? 13 : 18,
                      fontWeight: FontWeight.bold,
                      color: empty ? AppColors.textMuted : AppColors.ink)),
              const SizedBox(height: 2),
              Text(headSupervisorText(context, arabic: t.$2, english: t.$3),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ]),
          ),
          MotionIcon(t.$4, size: 18, color: AppColors.infoDark),
        ]),
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 8));
      rows.add(Row(children: [
        Expanded(child: tile(tiles[i])),
        const SizedBox(width: 8),
        Expanded(child: i + 1 < tiles.length ? tile(tiles[i + 1]) : const SizedBox.shrink()),
      ]));
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(headSupervisorText(context, arabic: 'الأداء', english: 'Performance'),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
        const SizedBox(height: 10),
        ...rows,
        const SizedBox(height: 8),
        Text(
            headSupervisorText(context,
                arabic: info.measuredDecisions == 0
                    ? 'وقت المراجعة بيتحسب من لحظة ما المشرف يفتح العنصر لحد قراره، ولسه مفيش قرارات اتقاست.'
                    : 'وقت المراجعة من فتح المشرف للعنصر لحد قراره (على ${info.measuredDecisions} قرار في آخر 30 يوم).',
                english: info.measuredDecisions == 0
                    ? 'Review time runs from opening an item to the decision; nothing measured yet.'
                    : 'Review time from opening to decision (${info.measuredDecisions} decisions, last 30 days).'),
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        if (info.handlesAds) ...[
          const SizedBox(height: 8),
          Text(
              headSupervisorText(context,
                  arabic: 'على كل قراراته على الإعلانات: ${info.approved} قبول • ${info.rejected} رفض من ${info.adDecisions}',
                  english: 'All ad decisions: ${info.approved} approved • ${info.rejected} rejected of ${info.adDecisions}'),
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }
}
