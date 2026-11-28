import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_complaint.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_complaints/complaint_escalation_parts.dart';

class WasalnyComplaintEscalationSheet extends StatelessWidget {
  final WasalnyComplaint complaint;
  final bool isArabic;
  final AppLocalizations l10n;

  const WasalnyComplaintEscalationSheet({super.key, 
    required this.complaint,
    required this.isArabic,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final sellerName =
        isArabic ? complaint.sellerNameAr : complaint.sellerNameEn;
    final buyerName = isArabic ? complaint.buyerNameAr : complaint.buyerNameEn;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.94;

    return Directionality(
      textDirection: isArabic ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                color: AppColors.primaryDark,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.wasalnyComplaintEscalationSheetKicker,
                        style: TextStyle(
                          color: AppColors.info,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      l10n.wasalnyComplaintEscalationSheetType,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                color: AppColors.background,
                child: Column(
                  children: [
                    Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.infoBorder,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 19,
                          backgroundColor: AppColors.cardBorder,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: l10n.wasalnyComplaintBackToList,
                            onPressed: () => Navigator.of(context).pop(false),
                            icon: MotionIcon(
                              Icons.arrow_back,
                              size: 19,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.wasalnyComplaintEscalationSheetTitle,
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                l10n.wasalnyComplaintEscalationSheetSubtitle,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.cardBorder,
                          child: MotionIcon(
                            Icons.person_outline,
                            size: 19,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ScrollFx(child: WasalnyEscalationSummaryCard(
                        complaint: complaint,
                        l10n: l10n,
                      )),
                      const SizedBox(height: 20),
                      ScrollFx(child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: AppColors.blueFill,
                          border: AppColors.blueEdge,
                          boxShadow: AppColors.blueGlow,
                          color: AppColors.primaryDark,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    l10n.wasalnyComplaintEscalationPolicyTitle,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    l10n.wasalnyComplaintEscalationPolicyBody,
                                    style: TextStyle(
                                      color: AppColors.cardBorder,
                                      fontSize: 11,
                                      height: 1.7,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            MotionIcon(
                              Icons.shield_outlined,
                              color: AppColors.info,
                              size: 22,
                            ),
                          ],
                        ),
                      )),
                      const SizedBox(height: 22),
                      ScrollFx(child: WasalnyEscalationSectionTitle(
                        title: l10n.wasalnyComplaintPartiesSection,
                        subtitle: l10n.wasalnyComplaintEscalationAuditTrail,
                      )),
                      const SizedBox(height: 8),
                      ScrollFx(child: Row(
                        children: [
                          Expanded(
                            child: WasalnyEscalationPartyCard(
                              label: l10n.wasalnyComplaintBuyer,
                              name: buyerName ??
                                  l10n.wasalnyComplaintPartyUnavailable,
                              icon: Icons.person_outline,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: WasalnyEscalationPartyCard(
                              label: l10n.wasalnyComplaintSeller,
                              name: sellerName ??
                                  l10n.wasalnyComplaintPartyUnavailable,
                              icon: Icons.storefront_outlined,
                            ),
                          ),
                        ],
                      )),
                      const SizedBox(height: 8),
                      ScrollFx(child: WasalnyEscalationEvidenceCard(
                        title: isArabic
                            ? complaint.itemTitleAr
                            : complaint.itemTitleEn,
                        description: isArabic
                            ? complaint.descriptionAr
                            : complaint.descriptionEn,
                        l10n: l10n,
                      )),
                      const SizedBox(height: 16),
                      ScrollFx(child: WasalnyEscalationSectionTitle(
                        title: l10n.wasalnyComplaintEscalationEvidenceTitle,
                        subtitle: l10n.wasalnyComplaintEscalationVerifiedLabel,
                      )),
                      const SizedBox(height: 8),
                      ScrollFx(child: WasalnyEscalationEvidenceCard(
                        title: l10n.wasalnyComplaintWarranty,
                        description: isArabic
                            ? complaint.warrantyTextAr ??
                                l10n.wasalnyComplaintEscalationNoWarranty
                            : complaint.warrantyTextEn ??
                                l10n.wasalnyComplaintEscalationNoWarranty,
                        l10n: l10n,
                        verified: true,
                      )),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  border: Border(
                    top: BorderSide(color: AppColors.surfaceHighlight),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(true),
                      icon: const MotionIcon(Icons.verified_user_outlined),
                      label: Text(
                        l10n.wasalnyComplaintEscalationConfirm,
                        textAlign: TextAlign.center,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.dangerDark,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const MotionIcon(Icons.close, size: 17),
                      label: Text(l10n.wasalnyComplaintBackToList),
                      style: TextButton.styleFrom(
                        backgroundColor: AppColors.surfaceHighlight,
                        foregroundColor: AppColors.textSecondary,
                        minimumSize: const Size.fromHeight(42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
