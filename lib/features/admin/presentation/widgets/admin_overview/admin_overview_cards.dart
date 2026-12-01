import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/domain/entities/admin_request.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_request_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class AdminWelcomeCard extends StatelessWidget {
  final int pending;

  const AdminWelcomeCard({super.key, required this.pending});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: AppColors.blueFill ?? LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.infoDark],
        ),
        border: AppColors.blueEdge,
        boxShadow: AppColors.blueGlow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const MotionIcon(Icons.shield_outlined,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            adminText(context,
                                ar: 'مرحباً، الأدمن العام',
                                en: 'Welcome, General Admin'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        MotionIcon(Icons.verified,
                            size: 15, color: AppColors.success),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      adminText(context,
                          ar: 'جلسة مشفرة • الصلاحيات الكاملة (Root)',
                          en: 'Encrypted session • Full (Root) access'),
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      adminText(context,
                          ar: 'المنظومة متصلة', en: 'System online'),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 9.5),
                    ),
                    const SizedBox(width: 5),
                    MotionIcon(Icons.circle,
                        size: 7, color: AppColors.success),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                MotionIcon(Icons.bolt_rounded,
                    size: 16, color: AppColors.success),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    pending == 0
                        ? adminText(context,
                            ar: 'لا طلبات بانتظار قرارك',
                            en: 'No requests awaiting your decision')
                        : adminText(context,
                            ar: '$pending طلب بانتظار قرارك',
                            en: '$pending request(s) awaiting your decision'),
                    style: const TextStyle(
                        color: Colors.white, fontSize: 10.5),
                  ),
                ),
                Text(
                  '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                  style:
                      const TextStyle(color: Colors.white60, fontSize: 9.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AdminAlertCard extends StatelessWidget {
  final AdminRequest request;

  /// Whether the request is financial (shown in the finance tab).
  final bool financial;
  final String time;
  final VoidCallback onPressed;

  const AdminAlertCard({
    super.key,
    required this.request,
    required this.financial,
    required this.time,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tag = adminKindLabel(context, request.kind);
    final tone = financial
        ? AdminTone.warning
        : request.kind == AdminRequestKind.deletion
            ? AdminTone.info
            : AdminTone.danger;
    final title = adminText(context, ar: request.titleAr, en: request.titleEn);
    final body = adminText(context, ar: request.detailsAr, en: request.detailsEn);
    final source = adminText(context, ar: request.fromAr, en: request.fromEn);
    final sourceIcon = financial
        ? Icons.verified_user_outlined
        : Icons.supervisor_account_outlined;
    final buttonLabel = adminText(context, ar: 'اتخاذ قرار', en: 'Decide');
    const filled = true;
    final buttonColor = financial ? AppColors.primaryDark : AppColors.dangerDark;
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MotionIcon(
                tone == AdminTone.danger
                    ? Icons.warning_amber_rounded
                    : tone == AdminTone.warning
                        ? Icons.account_balance_wallet_outlined
                        : Icons.shield_outlined,
                size: 18,
                color: adminToneColor(tone),
              ),
              const SizedBox(width: 6),
              AdminChip(label: tag, tone: tone),
              const Spacer(),
              Text(time,
                  style: TextStyle(
                      fontSize: 10, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              height: 1.4,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
                fontSize: 11.5, height: 1.55, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 120,
                child: AdminPrimaryButton(
                  label: buttonLabel,
                  color: buttonColor,
                  outlined: !filled,
                  onPressed: onPressed,
                ),
              ),
              const Spacer(),
              MotionIcon(sourceIcon, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  source,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
