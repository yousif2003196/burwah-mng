import 'dart:async';

import 'package:flutter/material.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/boss_operation.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/merchant_complaint.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_load_state.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_operations_cubit.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_complaint_details_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_intervention_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_request_review_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/common/boss_state_views.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_provider_escalations_panel.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_service_escalations_panel.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_escalations_panel.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_used_complaint_escalations_panel.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/requests/boss_operation_card.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/requests/boss_oversight_shortcuts.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/requests/boss_requests_governance_footer.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/requests/boss_requests_toolbar.dart';

/// The "all requests" tab: critical operations and disputes from `GET
/// api/BossOfSupervisor/orders-and-disputes`.
class HeadSupervisorRequestsScreen extends StatelessWidget {
  const HeadSupervisorRequestsScreen({super.key, this.focusType, this.focusId, this.focusEscalationId});

  /// From a notification: a supervisor's escalation waiting for the decision
  /// (shown first in the escalations panel at the top).
  final int? focusEscalationId;

  /// From a notification: the operation (an ad, a dispute or a report, and its
  /// id) that opens by itself once the list has loaded.
  final BossOperationType? focusType;
  final int? focusId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<BossOperationsCubit>()..load(),
      child: _RequestsView(focusType: focusType, focusId: focusId, focusEscalationId: focusEscalationId),
    );
  }
}

class _RequestsView extends StatefulWidget {
  const _RequestsView({this.focusType, this.focusId, this.focusEscalationId});

  final BossOperationType? focusType;
  final int? focusId;
  final int? focusEscalationId;

  @override
  State<_RequestsView> createState() => _RequestsViewState();
}

class _RequestsViewState extends State<_RequestsView> {
  final _search = TextEditingController();
  Timer? _searchDebounce;

  /// آخر قايمة مديرين وصلت: الفلتر بيفضل ظاهر أثناء التحميل.
  List<(int, String)> _managers = const [];

  late final _focus = NoticeFocus(widget.focusType == null ? null : widget.focusId);

  bool _isFocused(BossOperation o) => _focus.isFocused(o.id) && o.type == widget.focusType;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) context.read<BossOperationsCubit>().search(value);
    });
  }

  Future<void> _open(BossOperation operation, {required bool intervene}) async {
    final cubit = context.read<BossOperationsCubit>();
    if (operation.type == BossOperationType.report) {
      return _openReport(operation, cubit);
    }
    final message = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: intervene
              ? HeadSupervisorInterventionScreen(operation: operation)
              : HeadSupervisorRequestReviewScreen(operation: operation),
        ),
      ),
    );
    if (!mounted || message == null) return;
    showBossMessage(
      context,
      message,
      headSupervisorText(context,
          arabic: 'تم إرسال القرار بنجاح.', english: 'Decision sent.'),
    );
  }

  /// A report is a regular ticket in the executive manager' inbox: it opens
  /// in the complaint details screen with its decision.
  Future<void> _openReport(
      BossOperation operation, BossOperationsCubit cubit) async {
    final message = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => HeadSupervisorComplaintDetailsScreen(
          summary: MerchantComplaintSummary(
            id: operation.id,
            code: 'TCK-${operation.id}',
            title: operation.title,
            description: operation.reason,
            complainant: operation.category,
            status: operation.status,
            createdAt: operation.createdAt,
            linkType: 'order',
          ),
        ),
      ),
    );
    if (!mounted || message == null) return;
    showBossMessage(
      context,
      message,
      headSupervisorText(context,
          arabic: 'تم تنفيذ الإجراء بنجاح.', english: 'Action completed.'),
    );
    await cubit.refresh();
  }

  /// Opens the notification's operation once (as if tapped); takes no room in the list.
  Widget _openFocused(List<BossOperation> operations) {
    _focus.openOnce<BossOperation>(
      context,
      operations,
      (o) => o.type == widget.focusType ? o.id : null,
      (o) => _open(o, intervene: false),
    );
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BossOperationsCubit, BossOperationsState>(
      builder: (context, state) {
        final cubit = context.read<BossOperationsCubit>();
        final page = state.page;
        if (page is BossLoaded<BossOperationsPage>) _managers = page.data.managers;
        return ColoredBox(
          color: AppColors.background,
          child: RefreshIndicator(
            onRefresh: cubit.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                const ScrollFx(child: BossOversightShortcuts()),
                const SizedBox(height: 12),
                ScrollFx(
                  child: BossRequestsSearchBar(
                    controller: _search,
                    onChanged: _onSearchChanged,
                  ),
                ),
                const SizedBox(height: 10),
                ScrollFx(
                  child: BossRequestsFilterBar(
                    selected: state.filter,
                    selectedCount: page is BossLoaded<BossOperationsPage>
                        ? page.data.totalOperations
                        : null,
                    onChanged: cubit.changeFilter,
                  ),
                ),
                const SizedBox(height: 8),
                if (_managers.isNotEmpty)
                  OpsChips(padding: const EdgeInsets.only(bottom: 8), chips: [
                    OpsChipData(
                        headSupervisorText(context, arabic: 'كل مديرين الحركة', english: 'All managers'),
                        selected: state.managerId == null,
                        onTap: () => cubit.changeManager(null)),
                    for (final (id, name) in _managers)
                      OpsChipData(name,
                          selected: state.managerId == id, onTap: () => cubit.changeManager(id)),
                  ]),
                OpsChips(padding: const EdgeInsets.only(bottom: 12), chips: [
                  for (final d in const [7, 30, 90, 180])
                    OpsChipData(
                        headSupervisorText(context, arabic: 'آخر $d ${d <= 10 ? 'أيام' : 'يوم'}', english: 'Last $d days'),
                        selected: state.days == d,
                        onTap: () => cubit.changeDays(d)),
                ]),
                if (page is BossLoaded<BossOperationsPage>) ...[
                  ScrollFx(
                    child: BossRequestsSummary(
                        count: page.data.totalOperations),
                  ),
                  const SizedBox(height: 12),
                ],
                if (AuthSession.isSignedIn) ...[
                  HeadSupervisorEscalationsPanel(focusId: widget.focusEscalationId),
                  const SizedBox(height: 12),
                  const HeadServiceEscalationsPanel(),
                  const SizedBox(height: 12),
                  const HeadProviderEscalationsPanel(),
                  const SizedBox(height: 12),
                  const HeadUsedComplaintEscalationsPanel(),
                  const SizedBox(height: 12),
                ],
                ..._buildOperations(page, cubit, state.loadingMore),
                const ScrollFx(child: BossRequestsGovernanceFooter()),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildOperations(
    BossLoadState<BossOperationsPage> page,
    BossOperationsCubit cubit,
    bool loadingMore,
  ) {
    return switch (page) {
      BossLoading() => const [
          Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: BossLoadingView(),
          ),
        ],
      BossLoadFailure(:final message) => [
          BossErrorView(message: message, onRetry: cubit.load),
        ],
      BossLoaded(:final data) when data.operations.isEmpty => [
          BossEmptyView(
            message: headSupervisorText(context,
                arabic: 'لا توجد عمليات حرجة أو نزاعات أو بلاغات بانتظار القرار',
                english: 'No critical operations or disputes awaiting a decision'),
          ),
        ],
      BossLoaded(:final data) => [
          if (_focus.active) _openFocused(data.operations),
          if (data.truncated)
            OpsNote(
                headSupervisorText(context,
                    arabic: 'فيه عمليات أكتر من اللي ظاهر في الفترة دي، قلّل المدة أو ابحث.',
                    english: 'More operations than shown: shorten the period or search.'),
                tone: OpsTone.warning),
          for (final operation in focusFirst(data.operations, _focus.active ? widget.focusId : null,
              (o) => o.type == widget.focusType ? o.id : null)) ...[
            if (_isFocused(operation))
              NoticeFocusOutline(
                radius: 18,
                focused: true,
                child: BossOperationCard(
                  operation: operation,
                  onReview: () => _open(operation, intervene: false),
                  onIntervene: () => _open(operation, intervene: true),
                ),
              )
            else
            BossOperationCard(
              operation: operation,
              onReview: () => _open(operation, intervene: false),
              onIntervene: () => _open(operation, intervene: true),
            ),
            const SizedBox(height: 12),
          ],
          if (data.hasMore) ...[
            OpsButton(
              label: headSupervisorText(context, arabic: 'عرض أكتر', english: 'Show more'),
              kind: OpsButtonKind.outline,
              busy: loadingMore,
              onPressed: () async {
                final messenger = ScaffoldMessenger.maybeOf(context);
                final error = await cubit.loadMore();
                if (error != null) messenger?.showSnackBar(SnackBar(content: Text(error), backgroundColor: AppColors.danger));
              },
            ),
            const SizedBox(height: 12),
          ],
        ],
    };
  }
}
