import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/controllers/courier_applications_cubit.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applicant_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/expiring_documents_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/application_decision_sheet.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_supervisor_assign.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// Join requests (Main.png): counters, expiring-documents strip, search,
/// status filters and a card per request.
class CourierApplicationsScreen extends StatefulWidget {
  const CourierApplicationsScreen({super.key, this.asManager = false});

  /// مدير الحركة (أو المدير التنفيذي): طلبات المناديب اللي مفيش مشرف مناديب مغطّي مكانهم بس.
  /// من غير شريط المستندات اللي قرّبت تخلص (دي شغل مشرف المناديب، وإجراءاتها مقفولة على المدير)،
  /// ومع تنبيه على المندوب اللي محتاج تتحدد مدينته عشان يروح لمشرف المدينة.
  final bool asManager;

  @override
  State<CourierApplicationsScreen> createState() => _CourierApplicationsScreenState();
}

class _CourierApplicationsScreenState extends State<CourierApplicationsScreen> {
  late final CourierApplicationsCubit _cubit = CourierApplicationsCubit(csRepo)..load();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _cubit.close();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _cubit.search(text));
  }

  Future<void> _open(CourierApplication item) async {
    await pushPage<void>(context, CourierApplicantScreen(id: item.id));
    _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CourierApplicationsCubit, CourierApplicationsState>(
      bloc: _cubit,
      builder: (context, state) {
        final stats = state.stats;
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _cubit.loadMore();
            return false;
          },
          child: BrandRefreshIndicator(
            onRefresh: _cubit.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(14, 10, 14, widget.asManager ? 24 + MediaQuery.paddingOf(context).bottom : kOpsBottomGap),
              children: [
                OpsStatsRow(tiles: [
                  OpsStatTile(
                    value: '${stats?.pending ?? '—'}',
                    label: tr(context, 'بانتظار قرارك', 'Awaiting you'),
                    highlighted: true,
                    onTap: () => _cubit.setStatus(CourierStatus.pending),
                  ),
                  OpsStatTile(
                    value: '${stats?.onHold ?? '—'}',
                    label: tr(context, 'معلّقة', 'On hold'),
                    color: AppColors.warningDark,
                    onTap: () => _cubit.setStatus(CourierStatus.onHold),
                  ),
                  OpsStatTile(
                    value: '${stats?.approvedToday ?? '—'}',
                    label: tr(context, 'اتقبلوا النهارده', 'Accepted today'),
                    color: AppColors.success,
                    onTap: () => _cubit.setStatus(CourierStatus.approved),
                  ),
                  OpsStatTile(
                    value: '${stats?.rejected ?? '—'}',
                    label: tr(context, 'مرفوضة', 'Rejected'),
                    color: AppColors.danger,
                    onTap: () => _cubit.setStatus(CourierStatus.rejected),
                  ),
                ]),
                const SizedBox(height: 12),
                if (widget.asManager)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      tr(context, 'دول المناديب اللي مفيش مشرف مناديب على مدينتهم. اسند المندوب لمشرف مناديب يتابعه، أو حدد مدينته من صفحته عشان يروح لمشرف المدينة، أو قرر في طلبه بنفسك.',
                          'Couriers no couriers supervisor covers. Assign the courier to a supervisor, set his city from his page, or decide yourself.'),
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                if (!widget.asManager && (stats?.expiringDocs ?? 0) > 0)
                  OpsCard(
                    color: AppColors.warningLight,
                    borderColor: AppColors.warningBorder,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    onTap: () => pushPage<void>(context, const ExpiringDocumentsScreen()),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr(context, '${stats!.expiringDocs} مناديب مستنداتهم قرّبت تخلص',
                                '${stats!.expiringDocs} couriers have documents expiring'),
                            style: TextStyle(color: AppColors.warningDark, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(tr(context, 'عرض', 'View'), style: TextStyle(color: AppColors.warningDark)),
                        Icon(Icons.chevron_left, color: AppColors.warningDark),
                      ],
                    ),
                  ),
                OpsSearchField(
                  hint: tr(context, 'ابحث بالاسم أو رقم التليفون أو رقم الطلب', 'Search by name, phone or request number'),
                  onChanged: _onSearch,
                ),
                OpsChips(chips: [
                  OpsChipData(tr(context, 'بانتظار قرارك', 'Awaiting you'),
                      selected: state.status == CourierStatus.pending,
                      count: stats?.pending,
                      onTap: () => _cubit.setStatus(CourierStatus.pending)),
                  OpsChipData(tr(context, 'معلّقة', 'On hold'),
                      selected: state.status == CourierStatus.onHold,
                      count: stats?.onHold,
                      onTap: () => _cubit.setStatus(CourierStatus.onHold)),
                  OpsChipData(tr(context, 'مقبولة', 'Accepted'),
                      selected: state.status == CourierStatus.approved,
                      onTap: () => _cubit.setStatus(CourierStatus.approved)),
                  OpsChipData(tr(context, 'مرفوضة', 'Rejected'),
                      selected: state.status == CourierStatus.rejected,
                      onTap: () => _cubit.setStatus(CourierStatus.rejected)),
                ]),
                if (state.loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 50),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.error != null)
                  OpsErrorView(message: state.error!, onRetry: _cubit.load)
                else if (state.items.isEmpty)
                  OpsEmpty(
                    icon: Icons.how_to_reg_outlined,
                    text: widget.asManager
                        ? tr(context, 'مفيش مناديب من غير مشرف هنا', 'No couriers without a supervisor here')
                        : tr(context, 'مفيش طلبات هنا', 'No requests here'),
                  )
                else ...[
                  for (final item in state.items)
                    ApplicationCard(
                      item: item,
                      onOpen: () => _open(item),
                      onChanged: _cubit.load,
                      needsCityHint: widget.asManager && item.city.trim().isEmpty,
                      onAssignSupervisor: widget.asManager
                          ? () async {
                              if (await showAssignCourierSupervisorSheet(context, courierId: item.id)) _cubit.load();
                            }
                          : null,
                    ),
                  if (state.loadingMore)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class ApplicationCard extends StatelessWidget {
  const ApplicationCard({
    super.key,
    required this.item,
    required this.onOpen,
    required this.onChanged,
    this.needsCityHint = false,
    this.onAssignSupervisor,
  });

  /// للمدير التنفيذي: إسناد المندوب لمشرف مناديب يتابعه.
  final VoidCallback? onAssignSupervisor;

  final CourierApplication item;

  /// للمدير: المندوب ملوش مدينة، فمش تبع أي مشرف لحد ما تتحدد.
  final bool needsCityHint;
  final VoidCallback onOpen;
  final VoidCallback onChanged;

  Future<void> _accept(BuildContext context) async {
    if (await perform(context, csRepo.accept(item.id))) onChanged();
  }

  Future<void> _decide(BuildContext context, bool reject) async {
    final done = await showApplicationDecisionSheet(context, item: item, reject: reject);
    if (done == true) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final onHold = item.status == CourierStatus.onHold;
    final pending = item.status == CourierStatus.pending || item.docReviewPending;
    final statusBadge = switch (item.status) {
      CourierStatus.onHold => OpsBadge(tr(context, 'معلّق', 'On hold'), tone: OpsTone.warning),
      CourierStatus.approved when item.docReviewPending =>
        OpsBadge(tr(context, 'مستند جديد للمراجعة', 'New document to review'), tone: OpsTone.info),
      CourierStatus.approved => OpsBadge(tr(context, 'مقبول', 'Accepted'), tone: OpsTone.success),
      CourierStatus.rejected => OpsBadge(tr(context, 'مرفوض', 'Rejected'), tone: OpsTone.danger),
      _ => OpsBadge(tr(context, 'بانتظار قرارك', 'Awaiting you'), tone: OpsTone.info),
    };
    final details = [
      if (item.age != null) tr(context, '${item.age} سنة', '${item.age} yrs'),
      vehicleLabel(context, item.vehicleType),
      item.city,
    ].where((s) => s.isNotEmpty).join(' · ');
    final missing = item.missingDocs.map((k) => docKeyLabel(context, k)).join('، ');
    return OpsCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              statusBadge,
              const SizedBox(width: 6),
              if (!onHold)
                OpsBadge(
                  item.docsComplete
                      ? tr(context, 'المستندات كاملة ${item.docsPresent}/${item.docsTotal}',
                          'Documents complete ${item.docsPresent}/${item.docsTotal}')
                      : tr(context, 'ناقص مستند ${item.docsPresent}/${item.docsTotal}',
                          'Missing documents ${item.docsPresent}/${item.docsTotal}'),
                  tone: item.docsComplete ? OpsTone.success : OpsTone.warning,
                ),
              const Spacer(),
              OpsBadge('#${item.code}'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              OpsAvatar(name: item.name, image: item.image),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
                    if (details.isNotEmpty)
                      Text(details, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text(
                      [item.phone, if (item.createdAt != null) ago(context, item.createdAt)].where((s) => s.isNotEmpty).join(' · '),
                      style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                    ),
                    if (!item.docsComplete && missing.isNotEmpty && !onHold)
                      Text(tr(context, 'ناقص: $missing', 'Missing: $missing'),
                          style: TextStyle(fontSize: 11.5, color: AppColors.danger)),
                  ],
                ),
              ),
              TextButton(onPressed: onOpen, child: Text(tr(context, 'عرض البيانات', 'View details'))),
            ],
          ),
          if (needsCityHint) ...[
            const SizedBox(height: 6),
            Text(tr(context, 'ملوش مدينة: افتح صفحته وحدد مدينته', 'No city yet: open his page and set it'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.warningDark)),
          ],
          if (onHold && item.reason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tr(context, 'السبب: ${item.reason}', 'Reason: ${item.reason}'),
                style: TextStyle(fontSize: 12.5, color: AppColors.danger)),
          ],
          if (onAssignSupervisor != null) ...[
            const SizedBox(height: 10),
            OpsButton(
              label: tr(context, 'إسناد لمشرف مناديب', 'Assign to a couriers supervisor'),
              icon: Icons.person_add_alt_1_outlined,
              kind: OpsButtonKind.tonal,
              onPressed: onAssignSupervisor,
            ),
          ],
          const SizedBox(height: 10),
          if (onHold)
            OpsButton(
              label: tr(context, 'إعادة للمراجعة', 'Back to review'),
              kind: OpsButtonKind.outline,
              onPressed: () async {
                if (await perform(context, csRepo.reopen(item.id))) onChanged();
              },
            )
          else if (pending)
            OpsButtonRow(children: [
              if (context.can(Permission.hold))
                OpsButton(
                  label: tr(context, 'تعليق', 'Hold'),
                  kind: OpsButtonKind.warning,
                  onPressed: () => _decide(context, false),
                ),
              if (context.can(Permission.reject))
                OpsButton(
                  label: tr(context, 'رفض', 'Reject'),
                  kind: OpsButtonKind.danger,
                  onPressed: () => _decide(context, true),
                ),
              if (context.can(Permission.accept))
                OpsButton(
                  label: tr(context, 'قبول', 'Accept'),
                  // Accept stays disabled while any document is missing.
                  onPressed: item.docsComplete ? () => _accept(context) : null,
                ),
            ]),
        ],
      ),
    );
  }
}
