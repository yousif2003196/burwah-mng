import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';

class MerchantServerEscalationCard extends StatelessWidget {
  const MerchantServerEscalationCard({super.key, required this.record, this.onFollowUp});

  final SupervisorEscalationRecord record;

  /// Present when the head returned the escalation and the supervisor hasn't
  /// replied yet.
  final VoidCallback? onFollowUp;

  static String _stamp(DateTime? d) {
    if (d == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (record.status) {
      1 => (AppColors.successDark, AppColors.successLight),
      2 => (AppColors.warningDark, AppColors.warningLight),
      3 => (AppColors.dangerDark, AppColors.dangerLight),
      _ => (AppColors.infoDark, AppColors.infoLight),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: record.status == 2 ? AppColors.warningDark : AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(record.title,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                child: Text(record.statusText, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: fg)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('السبب: ${record.reason}', style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text('${record.refKey} • ${_stamp(record.createdAt)}', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          if (!record.pending) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
              child: Text(
                'قرار ${record.decidedByName.isEmpty ? 'المدير التنفيذي' : record.decidedByName}${record.decidedAt == null ? '' : ' (${_stamp(record.decidedAt)})'}: '
                '${record.decisionNote.isEmpty ? record.statusText : record.decisionNote}',
                style: TextStyle(fontSize: 12, height: 1.5, fontWeight: FontWeight.w700, color: fg),
              ),
            ),
          ],
          if (onFollowUp != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onFollowUp,
              icon: const Icon(Icons.reply_outlined, size: 18),
              label: const Text('الرد على التوجيه وإعادة التصعيد'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(42),
                backgroundColor: AppColors.warningDark,
              ),
            ),
          ] else if (record.returned) ...[
            const SizedBox(height: 8),
            Text('اترد على التوجيه ده في تصعيد أحدث (متابعة #${record.id}).',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }
}
