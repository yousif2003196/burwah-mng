import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/overview/overview_workflow_chart.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_activity_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_all_requests_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_decisions_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_pending_work_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

/// الأدمن: «نظرة عامة» في شغل مديرين الحركة. بتجمع كل مديرين الحركة في فلوتشارت واحد يوضّح الشغل ماشي إزاي
/// (وصل للمشرفين ← قراراتهم ← المعلّق/المرفوض مستني مدير الحركة ← قرارات مديرين الحركة ← التصعيدات)،
/// وتحته كارت لكل مدير حركة بأرقامه ومين متعلّق عنده شغل. كل مربع بيفتح القايمة بتاعته.
class AdminTmOverviewScreen extends StatefulWidget {
  const AdminTmOverviewScreen({super.key});

  @override
  State<AdminTmOverviewScreen> createState() => _AdminTmOverviewScreenState();
}

class _AdminTmOverviewScreenState extends State<AdminTmOverviewScreen> {
  late final _cubit = RemoteCubit<Json>(tmApi.managersOverview)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _openRequests({int? managerId, String? title}) => pushPage<void>(
        context,
        OpsPage(
          title: title ?? tr(context, 'كل الطلبات', 'All requests'),
          subtitle: tr(context, 'المعلّق والمرفوض عند المشرفين', 'Held and rejected by supervisors'),
          body: TmAllRequestsScreen(managerId: managerId),
        ),
      ).then((_) => _cubit.load());

  void _openPending({int? managerId, String? title}) =>
      pushPage<void>(context, TmPendingWorkScreen(managerId: managerId, title: title)).then((_) => _cubit.load());

  @override
  Widget build(BuildContext context) {
    return OpsRemoteList<Json>(
      cubit: _cubit,
      builder: (context, data) {
        final totals = data.obj('totals');
        final flow = data.obj('flow');
        final managers = data.objs('managers');
        final trend = data.objs('workflowTrend');
        return [
          _Hero(totals: totals),
          OpsSectionTitle(tr(context, 'سير الشغل · كل مديرين الحركة · آخر ${data.integer('days', 7)} أيام',
              'Workflow · all managers · last ${data.integer('days', 7)} days')),
          _FlowChart(
            flow: flow,
            onPending: () => _openPending(),
            onOutcome: (o) => pushPage<void>(context, TmActivityScreen(initialOutcome: o)),
            onWaiting: () => _openRequests(),
            onDecisions: () => pushPage<void>(context, const TmDecisionsScreen(initialStatus: 'mine')),
          ),
          const SizedBox(height: 4),
          if (trend.isNotEmpty) ...[
            HeadOverviewWorkflowChart(
              days: [for (final d in trend) DateTime.tryParse(d.str('date')) ?? DateTime.now()],
              trends: {
                'التجار': [for (final d in trend) d.integer('merchant')],
                'وصلني': [for (final d in trend) d.integer('wasalny')],
                'المنتجات': [for (final d in trend) d.integer('products')],
                'الخدمات': [for (final d in trend) d.integer('services')],
              },
            ),
            const SizedBox(height: 12),
          ],
          OpsSectionTitle(tr(context, 'مديرين الحركة (${managers.where((m) => !m.flag('isExecutive')).length})',
              'Traffic managers (${managers.where((m) => !m.flag('isExecutive')).length})')),
          if (managers.isEmpty)
            OpsEmpty(icon: Icons.account_tree_outlined, text: tr(context, 'مفيش مديرين حركة لسه', 'No traffic managers yet')),
          for (final m in managers)
            _ManagerCard(
              m: m,
              onPending: () => _openPending(managerId: m.intOrNull('id'), title: m.str('name')),
              onRequests: () => _openRequests(managerId: m.intOrNull('id'), title: m.str('name')),
            ),
        ];
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.totals});
  final Json totals;

  @override
  Widget build(BuildContext context) {
    Widget tile(String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: onDark)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: onDarkMuted)),
            ]),
          ),
        );
    return OpsCard(
      dark: true,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(context, 'متابعة كل مديرين الحركة', 'All traffic managers'), style: TextStyle(color: onDarkMuted, fontSize: 13.5)),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${totals.integer('managers')}', style: TextStyle(color: onDark, fontSize: 34, fontWeight: FontWeight.w800, height: 1)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              tr(context, 'مدير حركة · ${totals.integer('managersOnline')} متصل', 'managers · ${totals.integer('managersOnline')} online'),
              style: TextStyle(color: onDarkMuted, fontSize: 14),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          tile('${totals.integer('supervisorsOnline')}/${totals.integer('supervisors')}', tr(context, 'مشرف متصل', 'Supervisors online')),
          const SizedBox(width: 8),
          tile('${totals.integer('pendingAtSupervisors')}', tr(context, 'متعلّق عند المشرفين', 'At supervisors')),
          const SizedBox(width: 8),
          tile('${totals.integer('waitingForManagers')}', tr(context, 'مستني مدير الحركة', 'Waiting managers')),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          tile('${totals.integer('pendingOver24h')}', tr(context, 'متأخر +24 ساعة', 'Over 24h')),
          const SizedBox(width: 8),
          tile('${totals.integer('supervisorsWithoutManager')}', tr(context, 'مشرف من غير مدير', 'No manager')),
          const SizedBox(width: 8),
          tile('${totals.integer('complaintsOpen')}', tr(context, 'شكوى مفتوحة', 'Open complaints')),
        ]),
      ]),
    );
  }
}

/// الفلوتشارت: مراحل تحت بعض بأسهم، وكل مرحلة بتفتح قايمتها.
class _FlowChart extends StatelessWidget {
  const _FlowChart({
    required this.flow,
    required this.onPending,
    required this.onOutcome,
    required this.onWaiting,
    required this.onDecisions,
  });

  final Json flow;
  final VoidCallback onPending;
  final void Function(String outcome) onOutcome;
  final VoidCallback onWaiting;
  final VoidCallback onDecisions;

  @override
  Widget build(BuildContext context) {
    final sup = flow.obj('supervisorsDecisions');
    final tm = flow.obj('managerDecisions');
    final admin = flow.obj('adminDecisions');
    final approved = sup.integer('approved'), held = sup.integer('held'), rejected = sup.integer('rejected');
    final decided = approved + held + rejected;
    String pct(int v) => decided == 0 ? '0%' : '${(v * 100 / decided).round()}%';
    final bySub = flow.objs('pendingBySub');

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Stage(
        step: 1,
        color: AppColors.info,
        title: tr(context, 'وصل للمشرفين ولسه مستني قرارهم', 'At supervisors, waiting for their decision'),
        value: '${flow.integer('pendingAtSupervisors')}',
        onTap: onPending,
        footer: bySub.isEmpty
            ? null
            : Wrap(spacing: 6, runSpacing: 6, children: [
                for (final s in bySub) OpsBadge('${s.str('subAr')} · ${s.integer('count')}', tone: OpsTone.info),
              ]),
      ),
      const _Arrow(),
      _Stage(
        step: 2,
        color: AppColors.primaryDark,
        title: tr(context, 'قرارات المشرفين ($decided)', "Supervisors' decisions ($decided)"),
        child: Row(children: [
          _Box(value: '$approved', sub: pct(approved), label: tr(context, 'اتقبل واتنشر', 'Approved'), color: AppColors.successDark,
              fill: AppColors.successLight, onTap: () => onOutcome('approved')),
          const SizedBox(width: 6),
          _Box(value: '$held', sub: pct(held), label: tr(context, 'اتعلّق', 'Held'), color: AppColors.warningDark,
              fill: AppColors.warningLight, onTap: () => onOutcome('held')),
          const SizedBox(width: 6),
          _Box(value: '$rejected', sub: pct(rejected), label: tr(context, 'اترفض', 'Rejected'), color: AppColors.danger,
              fill: AppColors.dangerLight, onTap: () => onOutcome('rejected')),
        ]),
      ),
      const _Arrow(label: 'المعلّق والمرفوض'),
      _Stage(
        step: 3,
        color: AppColors.warningDark,
        title: tr(context, 'مستني قرار مدير الحركة', 'Waiting for a traffic manager'),
        onTap: onWaiting,
        child: Row(children: [
          _Box(value: '${flow.integer('waitingForManagers')}', label: tr(context, 'عند مديرين الحركة', 'At managers'),
              color: AppColors.warningDark, fill: AppColors.warningLight, onTap: onWaiting),
          const SizedBox(width: 6),
          _Box(value: '${flow.integer('waitingForExecutive')}', label: tr(context, 'عند المدير التنفيذي', 'At executive'),
              color: AppColors.purple, fill: AppColors.purple.withValues(alpha: 0.08), onTap: onWaiting),
        ]),
      ),
      const _Arrow(),
      _Stage(
        step: 4,
        color: AppColors.successDark,
        title: tr(context, 'قرارات مديرين الحركة (${tm.integer('total')})', "Managers' decisions (${tm.integer('total')})"),
        onTap: onDecisions,
        child: Column(children: [
          Row(children: [
            _Box(value: '${tm.integer('confirm')}', label: tr(context, 'أكّد قرار المشرف', 'Confirmed'), color: AppColors.info,
                fill: AppColors.infoLight, onTap: onDecisions),
            const SizedBox(width: 6),
            _Box(value: '${tm.integer('accept')}', label: tr(context, 'قبل', 'Accepted'), color: AppColors.successDark,
                fill: AppColors.successLight, onTap: onDecisions),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            _Box(value: '${tm.integer('reject')}', label: tr(context, 'رفض نهائي', 'Rejected'), color: AppColors.danger,
                fill: AppColors.dangerLight, onTap: onDecisions),
            const SizedBox(width: 6),
            _Box(value: '${tm.integer('redirect')}', label: tr(context, 'حوّل لمشرف تاني', 'Redirected'), color: AppColors.purple,
                fill: AppColors.purple.withValues(alpha: 0.08), onTap: onDecisions),
          ]),
          if (admin.integer('total') > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr(context, 'وقرارات الإدارة من هنا: ${admin.integer('total')}', 'Admin decisions here: ${admin.integer('total')}'),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
        ]),
      ),
      const _Arrow(label: 'التصعيدات'),
      _Stage(
        step: 5,
        color: AppColors.danger,
        title: tr(context, 'التصعيدات المفتوحة', 'Open escalations'),
        child: Row(children: [
          _Box(value: '${flow.integer('escalationsAtManagers')}', label: tr(context, 'عند مديرين الحركة', 'At managers'),
              color: AppColors.warningDark, fill: AppColors.warningLight),
          const SizedBox(width: 6),
          _Box(value: '${flow.integer('escalationsAtExecutive')}', label: tr(context, 'عند المدير التنفيذي', 'At executive'),
              color: AppColors.purple, fill: AppColors.purple.withValues(alpha: 0.08)),
          const SizedBox(width: 6),
          _Box(value: '${flow.integer('escalationsAtAdmin')}', label: tr(context, 'اترفع للإدارة', 'At admin'),
              color: AppColors.danger, fill: AppColors.dangerLight),
        ]),
      ),
      const SizedBox(height: 12),
    ]);
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.step, required this.color, required this.title, this.value, this.child, this.footer, this.onTap});

  final int step;
  final Color color;
  final String title;
  final String? value;
  final Widget? child;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OpsCard(
      margin: EdgeInsets.zero,
      onTap: onTap,
      borderColor: color.withValues(alpha: 0.35),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text('$step', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink))),
          if (value != null) Text(value!, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          if (onTap != null) Icon(Icons.chevron_left, color: AppColors.textMuted),
        ]),
        if (child != null) ...[const SizedBox(height: 10), child!],
        if (footer != null) ...[const SizedBox(height: 8), footer!],
      ]),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.value, required this.label, required this.color, required this.fill, this.sub, this.onTap});

  final String value;
  final String label;
  final String? sub;
  final Color color;
  final Color fill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: fill,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
                if (sub != null) ...[
                  const SizedBox(width: 4),
                  Text(sub!, style: TextStyle(fontSize: 11, color: color)),
                ],
              ]),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({this.label});
  final String? label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.arrow_downward_rounded, size: 20, color: AppColors.textMuted),
        if (label != null) ...[
          const SizedBox(width: 4),
          Text(label!, style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ],
      ]),
    );
  }
}

/// كارت مدير حركة واحد (أو «تبع المدير التنفيذي مباشرة» للمشرفين اللي ملهمش مدير شغال).
class _ManagerCard extends StatelessWidget {
  const _ManagerCard({required this.m, required this.onPending, required this.onRequests});

  final Json m;
  final VoidCallback onPending;
  final VoidCallback onRequests;

  @override
  Widget build(BuildContext context) {
    final executive = m.flag('isExecutive');
    final sup = m.obj('supervisorsDecisions');
    final tm = m.obj('managerDecisions');
    final busiest = m.objs('busiest');
    final over = m.integer('pendingOver24h');
    final oldestWaiting = m.date('oldestWaitingSince');
    Widget stat(String value, String label, {Color? color}) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: color ?? AppColors.ink)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ]),
        );
    return OpsCard(
      borderColor: over > 0 ? AppColors.warningBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsAvatar(
            name: m.str('name'),
            image: m.strOrNull('image'),
            dot: executive ? null : (m.flag('online') ? AppColors.success : AppColors.textMuted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.str('name'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: AppColors.ink)),
              Text(
                [
                  if (m.str('kindAr').isNotEmpty) m.str('kindAr'),
                  if (m.str('areasText').isNotEmpty) m.str('areasText'),
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              if (!executive)
                Text(
                  m.flag('online')
                      ? tr(context, '● متصل', '● Online')
                      : tr(context, '● مش متصل · آخر نشاط ${ago(context, m.date('lastActivityAt'))}',
                          '● Offline · last seen ${ago(context, m.date('lastActivityAt'))}'),
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: m.flag('online') ? AppColors.success : AppColors.textMuted),
                ),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          stat('${m.integer('supervisorsOnline')}/${m.integer('supervisors')}', tr(context, 'مشرف متصل', 'Online')),
          stat('${m.integer('pendingAtSupervisors')}', tr(context, 'متعلّق عند مشرفينه', 'At supervisors'),
              color: m.integer('pendingAtSupervisors') > 0 ? AppColors.warningDark : null),
          stat('${m.integer('waitingForManager')}', executive ? tr(context, 'مستني التنفيذي', 'Waiting exec') : tr(context, 'مستني قراره', 'Waiting him'),
              color: m.integer('waitingForManager') > 0 ? AppColors.danger : null),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          stat('${sup.integer('approved')}/${sup.integer('held')}/${sup.integer('rejected')}', tr(context, 'قبول/تعليق/رفض (7 أيام)', 'Approve/hold/reject (7d)')),
          stat('${tm.integer('total')}', executive ? tr(context, 'قرار مدير', 'Decisions') : tr(context, 'قرار ليه (7 أيام)', 'His decisions (7d)')),
          stat('${m.integer('escalationsOpen')}·${m.integer('complaintsOpen')}', tr(context, 'تصعيد·شكوى', 'Escal.·Compl.')),
        ]),
        if (m.objs('byType').isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in m.objs('byType'))
              OpsBadge(
                '${tmTypeLabel(context, t.str('type'))} ${t.integer('count')}${t.integer('pending') > 0 ? ' · ${t.integer('pending')} متعلّق' : ''}',
                tone: t.integer('pending') > 0 ? OpsTone.warning : OpsTone.neutral,
              ),
          ]),
        ],
        if (over > 0 || oldestWaiting != null) ...[
          const SizedBox(height: 8),
          Text(
            [
              if (over > 0) tr(context, '$over عملية متأخرة أكتر من 24 ساعة', '$over items over 24h'),
              if (oldestWaiting != null) tr(context, 'أقدم طلب مستني قراره من ${ago(context, oldestWaiting)}', 'Oldest waiting ${ago(context, oldestWaiting)}'),
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: AppColors.warningDark, fontWeight: FontWeight.w600),
          ),
        ],
        if (busiest.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(tr(context, 'أكتر مشرفين متعلّق عندهم شغل:', 'Most items waiting at:'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          for (final b in busiest)
            Text('• ${b.str('name')} (${b.str('typeAr')}) · ${b.integer('pending')}',
                style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
        ],
        const SizedBox(height: 10),
        OpsButtonRow(children: [
          OpsButton(label: tr(context, 'شغل مشرفينه', 'Supervisors\' work'), kind: OpsButtonKind.tonal, onPressed: onPending),
          OpsButton(label: tr(context, 'الطلبات المستنية', 'Waiting requests'), kind: OpsButtonKind.outline, onPressed: onRequests),
        ]),
      ]),
    );
  }
}
