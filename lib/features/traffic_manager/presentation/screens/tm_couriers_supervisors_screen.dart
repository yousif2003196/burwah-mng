import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_add_supervisor_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_detail_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_log_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_work_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart' show TmKindInfo;
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_manager_filter.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_requests_common.dart';

/// Couriers supervisor follow-up (TM_CourierSup.png): for each couriers
/// supervisor of the governorate, status, couriers, open tickets and custody
/// (with couriers / with him not deposited / confirmed); message, log, profile.
class TmCouriersSupervisorsScreen extends StatefulWidget {
  const TmCouriersSupervisorsScreen({super.key});

  @override
  State<TmCouriersSupervisorsScreen> createState() => _TmCouriersSupervisorsScreenState();
}

class _TmCouriersSupervisorsScreenState extends State<TmCouriersSupervisorsScreen> {
  int? _managerId;
  bool _admin = false;
  late final RemoteCubit<Map<String, dynamic>> _cubit =
      RemoteCubit<Map<String, dynamic>>(() => tmApi.couriersSupervisors(managerId: _managerId))..load();

  @override
  void initState() {
    super.initState();
    TmKindInfo.load().then((info) {
      if (mounted && info.isAdmin) setState(() => _admin = true);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _message(Map<String, dynamic> s) async {
    final name = s.str('name');
    final text = await askTmText(
      context,
      title: tr(context, 'رسالة لـ $name', 'Message to $name'),
      subtitle: tr(context, 'بتوصله إشعار', 'Sent as a notification'),
      label: tr(context, 'الرسالة أو التوجيه', 'Message or instruction'),
      confirm: tr(context, 'إرسال', 'Send'),
      minLength: 2,
      icon: Icons.chat_bubble_outline,
    );
    if (text == null || !mounted) return;
    await tmRun(context,
        () => tmApi.message(s.integer('id'),
            title: _admin ? tr(context, 'رسالة من الإدارة', 'Message from the admin') : tr(context, 'رسالة من مدير الحركة', 'Message from the traffic manager'),
            message: text));
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: _admin ? tr(context, 'مشرفين المناديب', 'Couriers supervisors') : tr(context, 'مشرف المناديب', 'Couriers supervisor'),
      subtitle: tr(context, 'متابعة لحظية', 'Live follow-up'),
      body: OpsRemoteList<Map<String, dynamic>>(
        cubit: _cubit,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        header: [
          TmManagerFilter(
            managerId: _managerId,
            onChanged: (id, _) {
              setState(() => _managerId = id);
              _cubit.load();
            },
          ),
        ],
        builder: (context, data) {
          final totals = data.obj('totals');
          final items = data.objs('items');
          if (items.isEmpty) {
            return [
              OpsEmpty(
                icon: Icons.delivery_dining_outlined,
                text: _admin
                    ? tr(context, 'مفيش مشرفين مناديب هنا', 'No couriers supervisors here')
                    : tr(context, 'مفيش مشرف مناديب تبعك', 'No couriers supervisor reports to you'),
              ),
            ];
          }
          return [
            if (items.length > 1) ...[
              OpsStatsRow(tiles: [
                OpsStatTile(
                    value: '${totals.integer('online')}/${totals.integer('supervisors')}',
                    label: tr(context, 'مشرف متصل', 'Online'),
                    highlighted: true),
                OpsStatTile(
                    value: '${totals.integer('couriersOnline')}/${totals.integer('couriers')}',
                    label: tr(context, 'مندوب متصل', 'Couriers online')),
                OpsStatTile(
                    value: '${totals.integer('pendingWork')}',
                    label: tr(context, 'متعلّق عندهم', 'Waiting at them'),
                    color: totals.integer('pendingWork') > 0 ? AppColors.warningDark : null),
              ]),
              const SizedBox(height: 8),
              OpsStatsRow(tiles: [
                OpsStatTile(value: money(totals.dbl('custodyOnHand')), label: tr(context, 'مع المناديب', 'With couriers'), color: AppColors.warningDark),
                OpsStatTile(value: money(totals.dbl('custodyPending')), label: tr(context, 'لسه متودعتش', 'Not deposited'), color: AppColors.warningDark),
                OpsStatTile(value: '${totals.integer('openTickets')}', label: tr(context, 'تذكرة مفتوحة', 'Open tickets')),
              ]),
              const SizedBox(height: 12),
            ],
            for (final s in items) ..._supervisor(context, s),
          ];
        },
      ),
    );
  }

  List<Widget> _supervisor(BuildContext context, Map<String, dynamic> s) {
    final online = s.flag('isOnline');
    final frozen = s.flag('isFrozen');
    final cities = s.str('areasText').isNotEmpty
        ? supervisorAreasShort(s.str('areasText'), arabic: isArabic(context))
        : s.objs('cities').map((c) => isArabic(context) ? c.str('name') : c.str('nameEn', c.str('name'))).join('، ');
    final decisions = s.obj('decisions7d');
    final oldest = s.date('oldestPendingSince');
    Widget box(String value, String label, {Color? color}) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: color ?? AppColors.ink)),
              Text(label, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            ]),
          ),
        );
    return [
      OpsCard(
        dark: true,
        child: Row(children: [
          OpsAvatar(name: s.str('name'), size: 52, dark: true, dot: frozen ? AppColors.danger : (online ? AppColors.success : AppColors.textMuted)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.str('name'), style: TextStyle(color: onDark, fontWeight: FontWeight.w800, fontSize: 17)),
              Text([tr(context, 'مشرف المناديب', 'Couriers supervisor'), if (cities.isNotEmpty) cities].join(' · '),
                  style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
              if (s.containsKey('managerId'))
                Text(
                  s.strOrNull('managerName') == null
                      ? tr(context, 'تبع المدير التنفيذي مباشرة', 'Reports to the executive director')
                      : tr(context, 'مدير الحركة: ${s.str('managerName')}', 'Traffic manager: ${s.str('managerName')}'),
                  style: TextStyle(color: onDarkMuted, fontSize: 12),
                ),
              if (s.str('phone').isNotEmpty)
                Text(s.str('phone'), textDirection: TextDirection.ltr, style: TextStyle(color: onDarkMuted, fontSize: 12)),
              Text(
                frozen
                    ? tr(context, '● موقوف', '● Suspended')
                    : online
                        ? tr(context, '● متصل', '● Online')
                        : tr(context, '● مش متصل · آخر نشاط ${ago(context, s.date('lastActivityAt'))}',
                            '● Offline · last seen ${ago(context, s.date('lastActivityAt'))}'),
                style: TextStyle(
                    color: frozen ? AppColors.danger : (online ? AppColors.success : onDarkMuted),
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5),
              ),
            ]),
          ),
        ]),
      ),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpsSectionTitle(tr(context, 'المناديب والتذاكر', 'Couriers & tickets')),
          Row(children: [
            box('${s.integer('couriers')}', tr(context, 'مندوب في نطاقه', 'Couriers in scope')),
            box('${s.integer('couriersWorking')}', tr(context, 'شغالين', 'Working')),
            box('${s.integer('couriersOnline')}', tr(context, 'متصلين دلوقتي', 'Online now'), color: AppColors.success),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            box('${s.integer('couriersSuspended')}', tr(context, 'موقوفين', 'Suspended'),
                color: s.integer('couriersSuspended') > 0 ? AppColors.danger : null),
            box('${s.integer('applications')}', tr(context, 'طلب انضمام', 'Applications'),
                color: s.integer('applications') > 0 ? AppColors.warningDark : null),
            box('${s.integer('openTickets')}', tr(context, 'تذكرة مفتوحة', 'Open tickets'),
                color: s.integer('openTickets') > 0 ? AppColors.warningDark : null),
          ]),
        ]),
      ),
      OpsCard(
        onTap: () => pushPage<void>(context, TmSupervisorWorkScreen(supervisorId: s.integer('id'), name: s.str('name'))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpsSectionTitle(tr(context, 'شغله وقراراته', 'His work & decisions'),
              trailing: Icon(Icons.chevron_left, color: AppColors.textMuted)),
          Row(children: [
            box('${s.integer('pendingWork')}', tr(context, 'متعلّق عنده دلوقتي', 'Waiting now'),
                color: s.integer('pendingWork') > 0 ? AppColors.warningDark : null),
            box('${s.integer('pendingOver24h')}', tr(context, 'متأخر +24 ساعة', 'Over 24h'),
                color: s.integer('pendingOver24h') > 0 ? AppColors.danger : null),
          ]),
          if (s.objs('pendingBySub').isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in s.objs('pendingBySub')) OpsBadge('${p.str('subAr')} · ${p.integer('count')}', tone: OpsTone.warning),
            ]),
          ],
          if (oldest != null) ...[
            const SizedBox(height: 6),
            Text(tr(context, 'أقدم عملية مستنياه من ${ago(context, oldest)}', 'Oldest waiting ${ago(context, oldest)}'),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
          const SizedBox(height: 8),
          Row(children: [
            box('${decisions.integer('approved')}', tr(context, 'قبول (7 أيام)', 'Approved (7d)'), color: AppColors.success),
            box('${decisions.integer('held')}', tr(context, 'تعليق', 'Held'), color: AppColors.warningDark),
            box('${decisions.integer('rejected')}', tr(context, 'رفض', 'Rejected'), color: AppColors.danger),
          ]),
        ]),
      ),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpsSectionTitle(tr(context, 'العهدة والإيداعات', 'Custody & deposits')),
          Row(children: [
            box(money(s.dbl('custodyOnHand')), tr(context, 'مع المناديب', 'With couriers'), color: AppColors.warningDark),
            box(money(s.dbl('custodyPending')), tr(context, 'مع المشرف · لسه متودعتش', 'With him · not deposited'),
                color: AppColors.warningDark),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            box(money(s.dbl('custodyConfirmed')), tr(context, 'إيداعات اتأكدت', 'Confirmed deposits'), color: AppColors.success),
            box('${s.integer('handoverRequests')}', tr(context, 'طلب تسليم عهدة مستني', 'Handover requests'),
                color: s.integer('handoverRequests') > 0 ? AppColors.warningDark : null),
          ]),
        ]),
      ),
      // نطاق المشرف (المدن) وصلاحياته من هنا مباشرة، من غير ما يدخل ملفه الكامل.
      OpsButton(
        label: tr(context, 'النطاق والصلاحيات', 'Scope & permissions'),
        icon: Icons.map_outlined,
        kind: OpsButtonKind.tonal,
        onPressed: () async {
          final ok = await pushPage<bool>(context, TmAddSupervisorScreen(supervisor: s));
          if (ok == true) _cubit.load();
        },
      ),
      const SizedBox(height: 8),
      OpsButtonRow(children: [
        OpsButton(label: tr(context, 'رسالة', 'Message'), kind: OpsButtonKind.tonal, onPressed: () => _message(s)),
        OpsButton(
          label: tr(context, 'السجل', 'Log'),
          kind: OpsButtonKind.outline,
          onPressed: () => pushPage<void>(context, TmSupervisorLogScreen(supervisorId: s.integer('id'), name: s.str('name'))),
        ),
        OpsButton(
          label: tr(context, 'ملفه الكامل', 'Full profile'),
          onPressed: () => pushPage<void>(context, TmSupervisorDetailScreen(supervisorId: s.integer('id'))).then((_) => _cubit.load()),
        ),
      ]),
      const SizedBox(height: 18),
    ];
  }
}
