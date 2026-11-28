import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_preferences_store.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/finance/domain/entities/finance_summary_entity.dart';

final _money = NumberFormat('#,##0', 'en_US');

/// An EGP amount for the admin finance screen, or "—" when unknown.
String adminEgp(BuildContext context, double? value) {
  if (value == null) return '—';
  final text = _money.format(value);
  return adminText(context, ar: '$text ج.م', en: 'EGP $text');
}

/// Dark banner at the top of the admin finance screen.
class AdminSovereignSessionBanner extends StatelessWidget {
  const AdminSovereignSessionBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primaryExtraDark,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const MotionIcon(Icons.shield_outlined, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    adminText(context,
                        ar: 'جلسة اعتماد سيادية مشفرة', en: 'Encrypted sovereign approval session'),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    adminText(context,
                        ar: 'صلاحية إطلاق الدفعات البنكية المباشرة عبر الربط المالي (SARIE)',
                        en: 'Authority to release direct bank payments via SARIE'),
                    style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                adminText(context, ar: '2FA مفعل', en: '2FA on'),
                style: const TextStyle(
                    color: AppPalette.teal5EEAD4,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
}

/// Total liquidity with its coverage bar.
class AdminLiquidityCard extends StatelessWidget {
  const AdminLiquidityCard({super.key, required this.summary});

  final FinanceSummaryEntity? summary;

  @override
  Widget build(BuildContext context) => AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: MotionIcon(Icons.account_balance_outlined,
                      color: AppColors.info),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    adminText(context,
                        ar: 'السيولة الإجمالية المتاحة', en: 'Total available liquidity'),
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
                AdminChip(
                    label: adminText(context, ar: 'جاهز للتسوية', en: 'Ready to settle'),
                    tone: AdminTone.success),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              adminEgp(context, summary?.totalLiquidity),
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  adminText(context,
                      ar: 'تغطية السيولة ${summary?.instantLiquidityCoverageRatio.toStringAsFixed(1) ?? '—'}%',
                      en: 'Liquidity coverage ${summary?.instantLiquidityCoverageRatio.toStringAsFixed(1) ?? '—'}%'),
                  style: TextStyle(
                      fontSize: 10.5, color: AppColors.successDark),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ((summary?.instantLiquidityCoverageRatio ?? 0) / 100)
                          .clamp(0.0, 1.0)
                          .toDouble(),
                      minHeight: 7,
                      backgroundColor: AppColors.surfaceLight,
                      valueColor: AlwaysStoppedAnimation(AppColors.successDark),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

/// Monthly commission and the amount awaiting the admin's signature.
class AdminFinanceStatsRow extends StatelessWidget {
  const AdminFinanceStatsRow({
    super.key,
    required this.summary,
    required this.pendingAmount,
    required this.pendingCount,
  });

  final FinanceSummaryEntity? summary;
  final double pendingAmount;
  final int pendingCount;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AdminCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      MotionIcon(Icons.circle, size: 8, color: AppColors.success),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          adminText(context, ar: 'عمولات المنصة (الشو)', en: 'Platform commissions'),
                          style: TextStyle(
                              fontSize: 10.5, color: AppColors.textSecondary),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(
                      adminEgp(context, summary?.monthlyCommissionEarned),
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      adminText(context, ar: 'عمولة الشهر الحالي', en: 'This month'),
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.successDark),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AdminCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      MotionIcon(Icons.circle, size: 8, color: AppColors.danger),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          adminText(context, ar: 'بانتظار توقيع الأدمن', en: 'Awaiting admin signature'),
                          style: TextStyle(
                              fontSize: 10.5, color: AppColors.textSecondary),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(
                      adminEgp(context, pendingAmount),
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.dangerDark),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      adminText(context,
                          ar: '$pendingCount طلب بانتظار قرارك',
                          en: '$pendingCount request(s) awaiting you'),
                      style: TextStyle(
                          fontSize: 10, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

/// One payment channel or bank: enable switch plus an edit/remove menu.
class AdminChannelRow extends StatelessWidget {
  const AdminChannelRow({
    super.key,
    required this.entry,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.onToggle,
    this.onEdit,
    this.onDelete,
  });

  final AdminChannelEntry entry;
  final String title;
  final String subtitle;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final icon = switch (entry.key) {
      'rajhi' => Icons.account_balance_outlined,
      'ahli' => Icons.apartment_outlined,
      'sarie' => Icons.bolt_rounded,
      'gateways' => Icons.credit_card_outlined,
      _ => Icons.account_balance_wallet_outlined,
    };
    final badge = entry.key == 'rajhi' && entry.title.isEmpty
        ? adminText(context, ar: 'رئيسي', en: 'Primary')
        : null;
    final hasMenu = onEdit != null || onDelete != null;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.infoLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: MotionIcon(icon, color: AppColors.info, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.bold)),
                    if (badge != null)
                      AdminChip(label: badge, tone: AdminTone.success),
                  ],
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Switch(
            value: enabled,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            activeThumbColor: AppColors.successDark,
            onChanged: onToggle,
          ),
          if (hasMenu)
            PopupMenuButton<String>(
              tooltip: adminText(context, ar: 'خيارات القناة', en: 'Channel options'),
              icon: const MotionIcon(Icons.more_vert, size: 20),
              padding: EdgeInsets.zero,
              onSelected: (v) {
                if (v == 'edit') onEdit?.call();
                if (v == 'delete') onDelete?.call();
              },
              itemBuilder: (menuContext) => [
                if (onEdit != null)
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(children: [
                      const MotionIcon(Icons.edit_outlined, size: 18),
                      const SizedBox(width: 10),
                      Text(adminText(menuContext, ar: 'تعديل', en: 'Edit')),
                    ]),
                  ),
                if (onDelete != null)
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(children: [
                      MotionIcon(Icons.delete_outline,
                          size: 18, color: AppColors.dangerDark),
                      const SizedBox(width: 10),
                      Text(adminText(menuContext, ar: 'حذف', en: 'Remove'),
                          style: TextStyle(color: AppColors.dangerDark)),
                    ]),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
