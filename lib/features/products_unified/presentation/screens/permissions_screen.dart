import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_expansion_screen.dart';

typedef _Access = ({bool review, bool hide});

/// صلاحياتي: النطاق والقرارات المسموحة (للعرض بس، التغيير من مدير الحركة).
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  late final _cubit = RemoteCubit<_Access>(_load)..load();

  Future<Either<Failure, _Access>> _load() async {
    await SupervisorScope.ensureLoaded(force: true);
    return sl<ProductsUnifiedApi>().access();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  List<String> _areas(SupervisorScope scope) {
    final ar = isArabic(context);
    String all(String governorate) => tr(context, '$governorate · كل المدن', '$governorate · all cities');
    return [
      if (scope.governorate.isNotEmpty)
        if (scope.allCities) all(ar ? scope.governorate : scope.governorateEn) else
          for (final c in scope.cities) ar ? c.name : c.nameEn,
      for (final area in scope.extraAreas)
        if (area.allCities) all(ar ? area.governorate : area.governorateEn) else
          for (final c in area.cities) ar ? c.name : c.nameEn,
    ];
  }

  @override
  Widget build(BuildContext context) => ProductsPage(
        title: tr(context, 'صلاحياتي', 'My permissions'),
        body: OpsRemoteList<_Access>(
          cubit: _cubit,
          padding: kProductsPagePadding,
          builder: (context, access) {
            final scope = SupervisorScope.current.value ?? const SupervisorScope();
            final areas = _areas(scope);
            final hold = scope.allows(Permission.hold) || scope.allows(Permission.suspend);
            return [
              OpsSectionTitle(tr(context, 'النطاق', 'Area')),
              OpsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (areas.isEmpty)
                      Text(tr(context, 'لسه متحددش', 'Not set yet'), style: cardMetaStyle)
                    else
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final a in areas) OpsBadge(a, tone: OpsTone.info, icon: Icons.place_outlined),
                      ]),
                    const SizedBox(height: 10),
                    Text(
                      tr(context, '${SupervisorScope.targetAr} بتاعك هو اللي بيحدد النطاق.',
                          'Your ${SupervisorScope.targetEn} sets the area.'),
                      style: cardMetaStyle,
                    ),
                    const SizedBox(height: 10),
                    ProductAction(
                      label: tr(context, 'اطلب توسيع النطاق', 'Ask for more cities'),
                      icon: Icons.add_location_alt_outlined,
                      onPressed: () => pushPage<void>(context, const ScopeExpansionScreen()),
                    ),
                  ],
                ),
              ),
              OpsSectionTitle(tr(context, 'القرارات', 'Decisions')),
              OpsCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(children: [
                  _PermissionRow(
                    tr(context, 'قبول الإعلانات', 'Approve ads'),
                    access.review && scope.allows(Permission.accept),
                  ),
                  _PermissionRow(
                    tr(context, 'رفض الإعلانات', 'Reject ads'),
                    access.review && scope.allows(Permission.reject),
                  ),
                  _PermissionRow(tr(context, 'تعليق الإعلانات', 'Put ads on hold'), access.hide && hold),
                  _PermissionRow(tr(context, 'تعديل بيانات الإعلان', 'Edit ads'), access.review),
                  _PermissionRow(
                    tr(context, 'اعتماد الترويج', 'Approve promotions'),
                    scope.allows(Permission.accept),
                  ),
                  _PermissionRow(
                    tr(context, 'تعليق ترويج مع استرداد', 'Suspend promotions with refund'),
                    scope.allows(Permission.suspend),
                  ),
                  _PermissionRow(
                    tr(context, 'تصعيد ل${SupervisorScope.targetAr}', 'Escalate to the ${SupervisorScope.targetEn}'),
                    scope.allows(Permission.escalate),
                    last: true,
                  ),
                ]),
              ),
            ];
          },
        ),
      );
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow(this.label, this.allowed, {this.last = false});
  final String label;
  final bool allowed;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.cardBorder))),
        child: Row(
          children: [
            Expanded(child: Text(label, style: cardTitleStyle.copyWith(fontSize: 13.5))),
            const SizedBox(width: 8),
            OpsBadge(
              allowed ? tr(context, 'مسموح', 'Allowed') : tr(context, 'مش مسموح', 'Not allowed'),
              tone: allowed ? OpsTone.success : OpsTone.danger,
            ),
          ],
        ),
      );
}
