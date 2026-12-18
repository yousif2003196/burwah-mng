import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_expansion_screen.dart';

/// Profile line for the existing supervisors (HANDOFF 5.2.1):
/// "Follows: traffic manager · governorate", the cities they cover, and any
/// extra governorates / cities outside their own.
/// Shows nothing until the scope loads, or for accounts without one.
class SupervisorScopeCard extends StatelessWidget {
  const SupervisorScopeCard({super.key, this.margin = const EdgeInsets.only(bottom: 12), this.showExpand = true});

  final EdgeInsetsGeometry margin;

  /// Shows the "request more cities" button (off on the request screen itself).
  final bool showExpand;

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    return ValueListenableBuilder<SupervisorScope?>(
      valueListenable: SupervisorScope.current,
      builder: (context, scope, _) {
        if (scope == null || (scope.managerId == null && scope.governorate.isEmpty && !scope.isGeneral)) {
          return const SizedBox.shrink();
        }
        final cities = scope.cities.map((c) => ar || c.nameEn.isEmpty ? c.name : c.nameEn).toList();
        return Container(
          margin: margin,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.account_tree_outlined, size: 18, color: AppColors.primaryDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${ar ? 'بيتبع' : 'Follows'}: ${scope.followsLine(ar)}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(ar ? 'المدن المسئول عنها' : 'Cities you cover', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              // الحساب العام ملوش محافظات: بيستلم كل اللي ملهوش مشرف في منطقته.
              if (scope.isGeneral)
                Text(ar ? 'كل المناطق اللي مفيهاش مشرف' : 'All areas without a supervisor', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink))
              else if (scope.allCities || cities.isEmpty)
                Text(ar ? 'كل مدن المحافظة' : 'All cities in the governorate', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink))
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final name in cities)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.infoLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.infoBorder),
                        ),
                        child: Text(name, style: TextStyle(fontSize: 12, color: AppColors.ink)),
                      ),
                  ],
                ),
              if (!scope.isGeneral)
                for (final a in scope.extraAreas) ...[
                  const SizedBox(height: 10),
                  Text(
                    ar ? 'كمان في ${a.governorate}' : 'Also in ${a.governorateEn}',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.allCities
                        ? (ar ? 'كل مدن المحافظة' : 'All cities in the governorate')
                        : a.cities.map((c) => ar || c.nameEn.isEmpty ? c.name : c.nameEn).join(ar ? '، ' : ', '),
                    style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                ],
              // يطلب مدن زيادة (في محافظته أو محافظة تانية) من مدير الحركة بتاعه.
              if (showExpand && !scope.isGeneral)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ScopeExpansionScreen())),
                    icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                    label: Text(ar ? 'طلب توسيع النطاق' : 'Request more cities'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
