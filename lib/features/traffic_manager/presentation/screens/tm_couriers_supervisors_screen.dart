import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_add_supervisor_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_detail_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_log_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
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
  late final RemoteCubit<Map<String, dynamic>> _cubit = RemoteCubit<Map<String, dynamic>>(tmApi.couriersSupervisors)..load();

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
        () => tmApi.message(s.integer('id'), title: tr(context, 'رسالة من مدير الحركة', 'Message from the traffic manager'), message: text));
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'مشرف المناديب', 'Couriers supervisor'),
      subtitle: tr(context, 'متابعة لحظية', 'Live follow-up'),
      body: OpsRemoteList<Map<String, dynamic>>(
        cubit: _cubit,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        builder: (context, data) {
          final totals = data.obj('totals');
          final items = data.objs('items');
          if (items.isEmpty) {
            return [OpsEmpty(icon: Icons.delivery_dining_outlined, text: tr(context, 'مفيش مشرف مناديب في محافظتك', 'No couriers supervisor in your governorate'))];
          }
          return [
            if (items.length > 1) ...[
              OpsStatsRow(tiles: [
                OpsStatTile(value: '${totals.integer('supervisors')}', label: tr(context, 'مشرف', 'Supervisors'), highlighted: true),
                OpsStatTile(value: money(totals.dbl('custodyOnHand')), label: tr(context, 'مع المناديب', 'With couriers'), color: AppColors.warningDark),
                OpsStatTile(value: money(totals.dbl('custodyPending')), label: tr(context, 'لسه متودعتش', 'Not deposited'), color: AppColors.warningDark),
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
    final cities = s.objs('cities').map((c) => isArabic(context) ? c.str('name') : c.str('nameEn', c.str('name'))).join('، ');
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
              Text(
                frozen
                    ? tr(context, '● موقوف', '● Suspended')
                    : online
                        ? tr(context, '● متصل', '● Online')
                        : tr(context, '● مش متصل', '● Offline'),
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
            box('${s.integer('openTickets')}', tr(context, 'تذكرة مفتوحة', 'Open tickets'),
                color: s.integer('openTickets') > 0 ? AppColors.warningDark : null),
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
