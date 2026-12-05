import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_escalation_store.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/requests_review/requests_review_misc.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

class RequestsReviewServiceRequestCard extends StatelessWidget {
  final RequestsReviewServiceRequest request;
  final bool isArabic;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDetails;
  final int commentCount;
  final VoidCallback onComment;
  final bool archived;
  final String decisionLabel;
  final VoidCallback onRestore;
  final ServicesEscalation? escalation;
  final VoidCallback onEscalate;
  final VoidCallback? onSuspend;

  const RequestsReviewServiceRequestCard({super.key, 
    required this.request,
    required this.isArabic,
    required this.onApprove,
    required this.onReject,
    required this.onDetails,
    required this.commentCount,
    required this.onComment,
    required this.archived,
    required this.decisionLabel,
    required this.onRestore,
    required this.escalation,
    required this.onEscalate,
    this.onSuspend,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final service = isArabic ? request.serviceAr : request.serviceEn;
    final provider = isArabic ? request.providerAr : request.providerEn;
    final location = isArabic ? request.locationAr : request.locationEn;
    final time = isArabic ? request.timeAr : request.timeEn;
    final description =
        isArabic ? request.descriptionAr : request.descriptionEn;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: MotionIcon(
                  request.icon,
                  color: AppColors.ink,
                  size: 25,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '#${request.id} • $time',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              RequestsReviewStatusBadge(
                label: archived
                    ? decisionLabel
                    : request.urgent
                        ? l10n.servicesUrgent
                        : l10n.servicesUnderReview,
                urgent: archived ? false : request.urgent,
              ),
            ],
          ),
          if (request.featured) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: RequestsReviewFeaturedBadge(label: l10n.servicesFeaturedRequest),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                MotionIcon(
                  Icons.person_pin_circle_outlined,
                  color: AppColors.ink,
                  size: 19,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    provider,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.infoBorder,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    l10n.servicesVerifiedProvider,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          RequestsReviewServiceIllustration(
            icon: request.icon,
            location: location,
            price: request.price,
            currency: l10n.servicesCurrency,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.servicesWorkDescription,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (request.urgent) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.dangerBorder),
              ),
              child: Text(
                l10n.servicesUrgentNotice,
                style: TextStyle(
                  color: AppColors.dangerDark,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (archived) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onRestore,
                icon: const MotionIcon(Icons.restart_alt),
                label: Text(
                  l10n.localeName.startsWith('ar')
                      ? 'إعادة إلى المراجعة'
                      : 'Return to review',
                ),
              ),
            ),
          ] else ...[
          Row(
            children: [
              if (context.can(Permission.reject)) Expanded(
                child: RequestsReviewDecisionButton(
                  label: l10n.servicesRejectAction,
                  icon: Icons.cancel_outlined,
                  onPressed: onReject,
                  rejected: true,
                ),
              ),
              const SizedBox(width: 8),
              if (context.can(Permission.accept)) Expanded(
                child: RequestsReviewDecisionButton(
                  label: l10n.servicesApproveAction,
                  icon: Icons.check_circle_outline,
                  onPressed: onApprove,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: escalation != null && !escalation!.canEscalateAgain
                ? Text(
                    '${isArabic ? 'مرفوع للرئيس' : 'With head'}: ${escalation!.status.labelAr}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : !context.can(Permission.escalate)
                ? const SizedBox.shrink()
                : OutlinedButton.icon(
                    onPressed: onEscalate,
                    icon: const MotionIcon(Icons.north_east, size: 16),
                    label: Text(isArabic
                        ? 'رفع ل${SupervisorScope.targetAr} (طلب مشبوه)'
                        : 'Escalate to head (suspicious)'),
                  ),
          ),
          if (onSuspend != null && !archived && context.can(Permission.suspend)) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onSuspend,
                icon: const MotionIcon(Icons.pause_circle_outline, size: 16),
                label: Text(isArabic ? 'تعليق الطلب' : 'Suspend request'),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: TextButton.icon(
                    onPressed: onDetails,
                    icon: const MotionIcon(Icons.visibility_outlined, size: 18),
                    label: Text(l10n.servicesViewDetails),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      backgroundColor: AppColors.surfaceLight,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton.icon(
                    onPressed: onComment,
                    icon: const MotionIcon(Icons.comment_outlined, size: 17),
                    label: Text(
                      commentCount == 0
                          ? l10n.servicesCommentAction
                          : '${l10n.servicesCommentAction} ($commentCount)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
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

class RequestsReviewFeaturedBadge extends StatelessWidget {
  final String label;

  const RequestsReviewFeaturedBadge({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.warningBorder,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(Icons.stars_rounded, color: AppColors.warningDark, size: 14),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: AppColors.warningDark,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class RequestsReviewServiceIllustration extends StatelessWidget {
  final IconData icon;
  final String location;
  final String price;
  final String currency;

  const RequestsReviewServiceIllustration({super.key, 
    required this.icon,
    required this.location,
    required this.price,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 124,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.cardBorder, AppColors.textSecondary, AppColors.infoDark],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: -45,
            child: MotionIcon(
              icon,
              size: 180,
              color: Colors.white.withValues(alpha: 0.3),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 10,
            child: RequestsReviewImageLabel(text: '$price $currency'),
          ),
          Positioned(
            right: 10,
            bottom: 10,
            child: RequestsReviewImageLabel(
              icon: Icons.location_on_outlined,
              text: location,
            ),
          ),
        ],
      ),
    );
  }
}

class RequestsReviewImageLabel extends StatelessWidget {
  final IconData? icon;
  final String text;

  const RequestsReviewImageLabel({super.key, this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primaryDark.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            MotionIcon(icon, color: Colors.white, size: 13),
            const SizedBox(width: 3),
          ],
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 10)),
        ],
      ),
    );
  }
}

class RequestsReviewStatusBadge extends StatelessWidget {
  final String label;
  final bool urgent;

  const RequestsReviewStatusBadge({super.key, required this.label, required this.urgent});

  @override
  Widget build(BuildContext context) {
    final color = urgent ? AppColors.dangerDark : AppColors.infoDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: urgent ? AppColors.dangerLight : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(
            urgent ? Icons.warning_amber_rounded : Icons.circle,
            color: color,
            size: 10,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class RequestsReviewDecisionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool rejected;

  const RequestsReviewDecisionButton({super.key, 
    required this.label,
    required this.icon,
    required this.onPressed,
    this.rejected = false,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = rejected ? AppColors.dangerDark : Colors.white;
    return SizedBox(
      height: 44,
      child: rejected
          ? OutlinedButton.icon(
              onPressed: onPressed,
              icon: MotionIcon(icon, size: 17),
              label: Text(label, maxLines: 1),
              style: OutlinedButton.styleFrom(
                foregroundColor: foreground,
                side: BorderSide(color: AppColors.borderLight),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            )
          : FilledButton.icon(
              onPressed: onPressed,
              icon: MotionIcon(icon, size: 17),
              label: Text(label, maxLines: 1),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: foreground,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
    );
  }
}
