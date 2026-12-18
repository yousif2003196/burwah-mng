import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_audit_store.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_roster_store.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_audit_record.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_load_state.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_overview_cubit.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/merchant_complaint.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_complaint_details_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_requests_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart' show CodOrderDetailsScreen;
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applicant_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_order_review_screen.dart'
    show CourierOrderReviewDetailsScreen;
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/stale_orders_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_supervisors_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/domain/entities/local_event.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_cards.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_data.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_panels.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/head_managers_activity.dart';

class HeadSupervisorOverviewScreen extends StatefulWidget {
  const HeadSupervisorOverviewScreen({super.key});

  @override
  State<HeadSupervisorOverviewScreen> createState() =>
      _HeadSupervisorOverviewScreenState();
}

class _HeadSupervisorOverviewScreenState
    extends State<HeadSupervisorOverviewScreen> {
  final _events = LocalEventStore();
  final _roster = HeadSupervisorRosterStore();
  final _audit = HeadSupervisorAuditStore();
  late Future<HeadOverviewData> _data;

  /// Critical operations and open complaints from `api/BossOfSupervisor`.
  late final BossOverviewCubit _api = sl<BossOverviewCubit>()..load();

  @override
  void initState() {
    super.initState();
    LocalEventStore.revision.addListener(_refresh);
    HeadSupervisorRosterStore.revision.addListener(_refresh);
    HeadSupervisorAuditStore.revision.addListener(_refresh);
    _data = _load();
  }

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_refresh);
    HeadSupervisorRosterStore.revision.removeListener(_refresh);
    HeadSupervisorAuditStore.revision.removeListener(_refresh);
    _api.close();
    super.dispose();
  }

  @override
  void reassemble() {
    super.reassemble();
    _data = _load();
  }

  void _refresh() {
    if (mounted) setState(() => _data = _load());
  }

  Future<void> _refreshAll() async {
    _refresh();
    await _api.load();
  }

  Future<HeadOverviewData> _load() async {
    if (HeadSupervisorApiDataSource.canUse) return _loadFromServer();
    final results = await Future.wait<Object>([
      _events.getEvents('head'),
      _roster.getAll(),
      _audit.getAll(),
    ]);
    final events = (results[0] as List<LocalEvent>)
        .where((event) =>
            event.recipient == 'head' && !event.id.startsWith('demo-'))
        .toList();
    final supervisors = results[1] as List<HeadSupervisorRecord>;
    final auditRecords = results[2] as List<HeadSupervisorAuditRecord>;
    final today = DateTime.now();
    final todayActions = auditRecords.where((record) {
      final date = record.occurredAt.toLocal();
      return date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
    }).length;
    final days = List<DateTime>.generate(
      7,
      (index) => DateTime(today.year, today.month, today.day - 6 + index),
    );
    const departmentSources = <String, String>{
      'التجار': 'merchant',
      'وصلني': 'wasalny',
      'المنتجات': 'products',
      'الخدمات': 'services',
    };
    return HeadOverviewData(
      activeSupervisors: supervisors
          .where((supervisor) =>
              !supervisor.suspended && !supervisor.deletionPending)
          .length,
      supervisors: supervisors,
      todayActions: todayActions,
      trendDays: days,
      workflowTrends: {
        for (final entry in departmentSources.entries)
          entry.key: [
            for (final day in days)
              events.where((event) {
                final createdAt = event.createdAt.toLocal();
                return event.source == entry.value &&
                    createdAt.year == day.year &&
                    createdAt.month == day.month &&
                    createdAt.day == day.day;
              }).length,
          ],
      },
    );
  }

  /// All dashboard indicators from the server: actual supervisor decisions
  /// instead of local events.
  Future<HeadOverviewData> _loadFromServer() async {
    final api = sl<HeadSupervisorApiDataSource>();
    final results = await Future.wait<Object>([
      api.getDashboard(),
      _roster.getAll(),
      // «مشرف نشط» بقى عدد مديرين الحركة المتصلين.
      api.getTrafficManagers().catchError((Object _) => <Map<String, dynamic>>[]),
    ]);
    final dashboard = results[0] as HeadSupervisorDashboard;
    // المدير التنفيذي بيشوف مديرين الحركة (والمالية) بس؛ المشرفين من ملف مدير الحركة.
    final supervisors = (results[1] as List<HeadSupervisorRecord>)
        .where((s) =>
            s.accountId == HeadSupervisorApiDataSource.trafficManagerAccount ||
            s.accountId == 'finance')
        .toList();
    final managers = results[2] as List<Map<String, dynamic>>;
    final today = DateTime.now();
    final trend = dashboard.trend.isNotEmpty
        ? dashboard.trend
        : [
            for (var index = 0; index < 7; index++)
              HeadSupervisorTrendDay(
                date: DateTime(today.year, today.month, today.day - 6 + index),
                merchant: 0,
                wasalny: 0,
                products: 0,
                services: 0,
              ),
          ];
    final days = [for (final day in trend) day.date];
    return HeadOverviewData(
      activeSupervisors: managers.where((m) => m['isOnline'] == true).length,
      supervisors: supervisors,
      todayActions: dashboard.todayActions,
      trendDays: days,
      workflowTrends: {
        'التجار': [for (final day in trend) day.merchant],
        'وصلني': [for (final day in trend) day.wasalny],
        'المنتجات': [for (final day in trend) day.products],
        'الخدمات': [for (final day in trend) day.services],
      },
    );
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (routeContext) => Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          title: Text(
            headSupervisorText(
              routeContext,
              arabic: page is HeadSupervisorSupervisorsScreen
                  ? 'المشرفون'
                  : page is HeadSupervisorRequestsScreen
                      ? 'كل الطلبات'
                      : 'الشكاوى',
              english: page is HeadSupervisorSupervisorsScreen
                  ? 'Supervisors'
                  : page is HeadSupervisorRequestsScreen
                      ? 'All requests'
                      : 'Complaints',
            ),
            style: TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          elevation: 0,
          centerTitle: true,
        ),
        body: page,
      ),
    ));
  }
  /// الشكوى تتفتح بتفاصيلها مباشرة؛ الباقي في "كل الطلبات" (لوحات التصعيد فوق القايمة).
  Future<void> _openItem(BuildContext context, BossDecisionItem item) async {
    final source = item.source;
    if (source is MerchantComplaintSummary) {
      await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => HeadSupervisorComplaintDetailsScreen(summary: source),
      ));
      if (mounted) await _api.load();
      return;
    }
    // طلب مناديب في مكان مفيهوش مشرف: يفتح الطلب نفسه، وبعد القرار الرقم يتحدث.
    if (source is BossCourierPending) {
      final page = _courierPage(source);
      if (page != null) {
        await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
        if (mounted) await _api.load();
        return;
      }
    }
    _open(context, const HeadSupervisorRequestsScreen());
  }

  Widget? _courierPage(BossCourierPending item) {
    Widget framed(String title, Widget body) => Scaffold(
          backgroundColor: AppColors.scaffold,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.ink,
            title: Text(title),
          ),
          body: body,
        );
    return switch (item.type) {
      'courier_application' => CourierApplicantScreen(id: item.refId),
      'courier_review' => CourierOrderReviewDetailsScreen(
          orderId: item.refId, canSupervise: true, canFinance: false),
      'cod_approval' => framed(item.title, CodOrderDetailsScreen(orderId: item.refId)),
      'stale_courier_order' => framed(item.title, const StaleOrdersScreen()),
      _ => null,
    };
  }


  @override
  Widget build(BuildContext context) =>
      BlocBuilder<BossOverviewCubit, BossOverviewState>(
        bloc: _api,
        builder: _buildBody,
      );

  Widget _buildBody(BuildContext context, BossOverviewState api) {
    final apiData = api is BossLoaded<BossOverviewSnapshot> ? api.data : null;
    final pendingRequests = apiData?.pendingDecisions ?? 0;
    final openComplaints = apiData?.openComplaints ?? 0;
    return ColoredBox(
        color: AppColors.scaffold,
        child: FutureBuilder<HeadOverviewData>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(headSupervisorText(context,
                      arabic: 'تعذر تحميل مؤشرات لوحة المتابعة.',
                      english: 'Could not load dashboard metrics.')),
                  TextButton(
                    onPressed: _refreshAll,
                    child: Text(headSupervisorText(context,
                        arabic: 'إعادة المحاولة', english: 'Retry')),
                  ),
                ]),
              );
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snapshot.data;
            if (data == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                ScrollFx(child: HeadOverviewHeroCard(
                  pending: pendingRequests,
                  todayActions: data.todayActions,
                  activeSupervisors: data.activeSupervisors,
                  openComplaints: openComplaints,
                )),
                const SizedBox(height: 18),
                ScrollFx(child: HeadOverviewSectionTitle(
                  title: headSupervisorText(context,
                      arabic: 'يحتاج قرارك الآن',
                      english: 'Needs your decision'),
                  action: headSupervisorText(context,
                      arabic: 'عرض الكل', english: 'View all'),
                  onAction: () => _open(
                      context, const HeadSupervisorRequestsScreen()),
                )),
                const SizedBox(height: 10),
                ScrollFx(child: HeadOverviewPendingWorkPanel(
                  state: api,
                  onRetry: _api.load,
                  onOpen: (item) => _openItem(context, item),
                )),
                const SizedBox(height: 12),
                // كارت لكل مدير حركة، والضغط عليه بيفتح متابعته.
                ScrollFx(child: HeadManagersActivity(
                  days: data.trendDays,
                  trends: data.workflowTrends,
                )),
                const SizedBox(height: 12),
                ScrollFx(child: HeadOverviewSupervisorStrip(
                  supervisors: data.supervisors,
                  onShowAll: () => _open(
                      context, const HeadSupervisorSupervisorsScreen()),
                )),
              ],
            );
          },
        ),
      );
  }
}
