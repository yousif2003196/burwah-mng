import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_workflow_chart.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_activity_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_flow_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_override_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_pending_work_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

class TmHomeData {
  final Json home;
  final int openComplaints;
  const TmHomeData(this.home, this.openComplaints);
}

/// Traffic manager home (TM_Home.png): navy summary card, city filter,
/// today's supervisor decisions, and the head supervisor's workflow chart
/// (same widget) filtered by the selected city.
class TmHomeScreen extends StatefulWidget {
  const TmHomeScreen({super.key, this.onCounts});

  /// Reports (waiting requests, open complaints) for the tab badges.
  final void Function(int waiting, int complaints)? onCounts;

  @override
  State<TmHomeScreen> createState() => _TmHomeScreenState();
}

class _TmHomeScreenState extends State<TmHomeScreen> {
  int? _cityId;
  late final _cubit = RemoteCubit<TmHomeData>(_load)..load();

  Future<Either<Failure, TmHomeData>> _load() async {
    final results = await Future.wait([tmApi.home(cityId: _cityId), tmApi.complaints(status: 'open')]);
    final complaints = results[1].fold((_) => 0, (c) => c.obj('counts').integer('total'));
    return results[0].map((home) {
      widget.onCounts?.call(home.obj('cards').integer('waitingRequests'), complaints);
      return TmHomeData(home, complaints);
    });
  }

  void _setCity(int? id) {
    if (id == _cityId) return;
    setState(() => _cityId = id);
    _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OpsRemoteList<TmHomeData>(
      cubit: _cubit,
      builder: (context, data) {
        final h = data.home;
        final cards = h.obj('cards');
        final today = h.obj('today');
        final trend = h.objs('workflowTrend');
        final waiting = h.objs('latestWaiting');
        final actionsToday = today.integer('approved') + today.integer('held') + today.integer('rejected');
        return [
          _HeroCard(
            waiting: cards.integer('waitingRequests'),
            online: cards.integer('online'),
            supervisors: cards.integer('supervisors'),
            actionsToday: actionsToday,
            complaints: data.openComplaints,
          ),
          // المتعلّق عند المشرفين نفسهم (مستني قرارهم) ← تقارير شغل كل مشرف.
          OpsCard(
            onTap: () => pushPage<void>(context, const TmPendingWorkScreen()),
            child: Row(children: [
              Icon(Icons.hourglass_top_rounded, color: AppColors.warningDark),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    tr(context, '${cards.integer('pendingAtSupervisors')} عملية متعلّقة عند مشرفينك',
                        '${cards.integer('pendingAtSupervisors')} items waiting at your supervisors'),
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                  Text(tr(context, 'شوف مين متعلّق عنده إيه وتقرير شغل كل مشرف', 'See who has what waiting, and each supervisor\'s report'),
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              Icon(Icons.chevron_left, color: AppColors.textMuted),
            ]),
          ),
          TmCityFilter(cityId: _cityId, onChanged: _setCity),
          OpsSectionTitle(
            tr(context, 'موجز قرارات المشرفين · النهارده', "Supervisors' decisions · today"),
            trailing: TextButton(
              onPressed: () => pushPage<void>(context, TmActivityScreen(cityId: _cityId)),
              child: Text(tr(context, 'كل النشاط ←', 'All activity →'),
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.info)),
            ),
          ),
          Row(children: [
            _OutcomeCard('approved', today.integer('approved'), tr(context, 'اتقبلت', 'Approved'), AppColors.success, AppColors.successLight),
            const SizedBox(width: 8),
            _OutcomeCard('held', today.integer('held'), tr(context, 'اتعلّقت', 'On hold'), AppColors.warningDark, AppColors.warningLight),
            const SizedBox(width: 8),
            _OutcomeCard('rejected', today.integer('rejected'), tr(context, 'اترفضت', 'Rejected'), AppColors.danger, AppColors.dangerLight),
          ]),
          const SizedBox(height: 12),
          Stack(children: [
            HeadOverviewWorkflowChart(
              days: [for (final d in trend) DateTime.tryParse(d.str('date')) ?? DateTime.now()],
              trends: {
                'التجار': [for (final d in trend) d.integer('merchant')],
                'وصلني': [for (final d in trend) d.integer('wasalny')],
                'المنتجات': [for (final d in trend) d.integer('products')],
                'الخدمات': [for (final d in trend) d.integer('services')],
              },
            ),
            PositionedDirectional(
              top: 8,
              end: 8,
              child: TextButton(
                onPressed: () => pushPage<void>(context, TmFlowScreen(initialCityId: _cityId)),
                child: Text(tr(context, 'التفاصيل ←', 'Details →'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.info)),
              ),
            ),
          ]),
          if (waiting.isNotEmpty) ...[
            const SizedBox(height: 12),
            OpsSectionTitle(tr(context, 'بانتظار قرارك', 'Waiting for your decision')),
            for (final item in waiting)
              OpsCard(
                onTap: () async {
                  final done = await pushPage<bool>(context, TmOverrideScreen(item: item));
                  if (done == true) _cubit.load();
                },
                child: Row(children: [
                  OpsBadge(
                    item.str('statusAr', item.str('status')),
                    tone: item.str('status') == 'held' ? OpsTone.warning : OpsTone.danger,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(item.str('title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                      Text('${item.str('kindAr')} · ${item.str('supervisorName')}',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ]),
                  ),
                  Icon(Icons.chevron_left, color: AppColors.textMuted),
                ]),
              ),
          ],
        ];
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.waiting,
    required this.online,
    required this.supervisors,
    required this.actionsToday,
    required this.complaints,
  });

  final int waiting;
  final int online;
  final int supervisors;
  final int actionsToday;
  final int complaints;

  @override
  Widget build(BuildContext context) {
    Widget tile(String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: onDark)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: onDarkMuted)),
            ]),
          ),
        );

    return OpsCard(
      dark: true,
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(context, 'مرحباً مدير الحركة', 'Welcome, traffic manager'),
                  style: TextStyle(color: onDarkMuted, fontSize: 13.5)),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('$waiting', style: TextStyle(color: onDark, fontSize: 34, fontWeight: FontWeight.w800, height: 1)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(tr(context, 'طلبات بانتظار قرارك', 'requests waiting for you'),
                      style: TextStyle(color: onDarkMuted, fontSize: 14)),
                ),
              ]),
            ]),
          ),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.shield_outlined, color: onDark, size: 28),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          tile('$online/$supervisors', tr(context, 'مشرف متصل', 'Online')),
          const SizedBox(width: 8),
          tile('$actionsToday', tr(context, 'إجراء النهارده', 'Actions today')),
          const SizedBox(width: 8),
          tile('$complaints', tr(context, 'شكاوى مفتوحة', 'Open complaints')),
        ]),
      ]),
    );
  }
}

class _OutcomeCard extends StatelessWidget {
  const _OutcomeCard(this.status, this.count, this.label, this.color, this.fill);

  final String status;
  final int count;
  final String label;
  final Color color;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: OpsCard(
        margin: EdgeInsets.zero,
        color: fill,
        borderColor: color.withValues(alpha: 0.25),
        onTap: () => pushPage<void>(context, TmActivityScreen(initialOutcome: status, initialDays: 1)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$count', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
          Text(tr(context, 'اضغط للقائمة', 'Open list'), style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ]),
      ),
    );
  }
}
