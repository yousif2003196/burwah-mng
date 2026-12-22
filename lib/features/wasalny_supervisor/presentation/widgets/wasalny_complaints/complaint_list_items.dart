import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:intl/intl.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_complaint.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class WasalnyComplaintsEmptyNote extends StatelessWidget {
  const WasalnyComplaintsEmptyNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(Icons.inbox_outlined, size: 44, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
}

/// A card for one of my escalations: its type, status and the head of
/// supervisors' decision.
class WasalnyMyEscalationCard extends StatelessWidget {
  const WasalnyMyEscalationCard({super.key, 
    required this.record,
    required this.isArabic,
    required this.onTap,
  });

  final SupervisorEscalationRecord record;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color color, String label) = switch (record.status) {
      0 => (AppColors.warningDark, record.statusText.isNotEmpty ? record.statusText : isArabic ? 'مستني قرار' : 'Awaiting a decision'),
      1 => (AppColors.successDark, isArabic ? 'اتحسم' : 'Resolved'),
      2 => (AppColors.info, isArabic ? 'رجع لك' : 'Returned to you'),
      3 => (AppColors.danger, isArabic ? 'اترفع للأدمن' : 'Raised to admin'),
      _ => (AppColors.textSecondary, record.statusText),
    };
    final isRequest = record.refKey.startsWith('REQ-');
    final at = record.decidedAt ?? record.createdAt;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isRequest ? Icons.receipt_long_outlined : Icons.report_gmailerrorred_outlined,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${isRequest ? (isArabic ? 'طلب وصلني' : 'Wasalny request') : (isArabic ? 'شكوى' : 'Complaint')} • #${record.refKey}',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                record.title,
                style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
              ),
              if (record.reason.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '${isArabic ? 'سبب التصعيد' : 'Reason'}: ${record.reason}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
              if (record.decisionNote.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${isArabic ? 'القرار' : 'Decision'}: ${record.decisionNote}',
                    style: TextStyle(color: AppColors.textPrimary, fontSize: 12),
                  ),
                ),
              ],
              if (at != null) ...[
                const SizedBox(height: 8),
                Text(
                  DateFormat('yyyy/MM/dd HH:mm').format(at),
                  textDirection: ui.TextDirection.ltr,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 10.5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class WasalnyComplaintsErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const WasalnyComplaintsErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const MotionIcon(Icons.refresh),
                label:
                    Text(AppLocalizations.of(context)!.wasalnyComplaintsRetry),
              ),
            ],
          ),
        ),
      );
}

class WasalnyComplaintListTile extends StatelessWidget {
  final WasalnyComplaint complaint;
  final bool isArabic;
  final AppLocalizations l10n;
  final VoidCallback onTap;
  const WasalnyComplaintListTile({super.key, 
    required this.complaint,
    required this.isArabic,
    required this.l10n,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final buyerName = isArabic ? complaint.buyerNameAr : complaint.buyerNameEn;
    final sellerName =
        isArabic ? complaint.sellerNameAr : complaint.sellerNameEn;

    return Card(
      margin: EdgeInsets.zero,
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  MotionIcon(Icons.report_problem_outlined,
                      color: AppColors.warningDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.wasalnyComplaintReferenceWithId(complaint.id),
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  WasalnyComplaintStatusBadge(status: complaint.status, l10n: l10n),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                isArabic ? complaint.titleAr : complaint.titleEn,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                isArabic ? complaint.itemTitleAr : complaint.itemTitleEn,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              if (sellerName != null || buyerName != null) ...[
                const SizedBox(height: 7),
                Text(
                  '${sellerName ?? l10n.wasalnyComplaintPartyUnavailable}  •  ${buyerName ?? l10n.wasalnyComplaintPartyUnavailable}',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isArabic ? complaint.timeAgoAr : complaint.timeAgoEn,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Text(
                    l10n.wasalnyComplaintOpenDetails,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WasalnyComplaintStatusBadge extends StatelessWidget {
  final WasalnyComplaintStatus status;
  final AppLocalizations l10n;

  const WasalnyComplaintStatusBadge({super.key, required this.status, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      WasalnyComplaintStatus.underReview => (
          l10n.wasalnyComplaintOpenStatus,
          AppColors.warningDark
        ),
      WasalnyComplaintStatus.escalatedToChief => (
          l10n.wasalnyComplaintEscalatedStatus,
          AppColors.info
        ),
      WasalnyComplaintStatus.actionTakenBlocked => (
          l10n.wasalnyComplaintActionTakenStatus,
          AppColors.danger
        ),
      WasalnyComplaintStatus.resolved => (
          l10n.wasalnyComplaintResolvedStatus,
          AppColors.successDark
        ),
      WasalnyComplaintStatus.returnedByHead => (
          l10n.localeName.startsWith('ar')
              ? 'رجعت لك للمراجعة'
              : 'Returned to you',
          AppColors.warningDark
        ),
      WasalnyComplaintStatus.escalatedToAdmin => (
          l10n.localeName.startsWith('ar')
              ? 'عند الأدمن (عبر المدير التنفيذي)'
              : 'With admin (via head)',
          AppColors.dangerDark
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
