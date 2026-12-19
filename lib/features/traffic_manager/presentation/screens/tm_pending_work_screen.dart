import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_work_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

/// "Supervisors' work": every one of the manager's supervisors with how much
/// is waiting for his own decision right now (ads, used / Wasalny, service
/// requests, merchant sign-ups and products, courier join requests), the
/// oldest one and how many waited over 24 hours. A tap opens his work report
/// (waiting / approved / held / rejected).
class TmPendingWorkScreen extends StatefulWidget {
  const TmPendingWorkScreen({super.key, this.initialType, this.managerId, this.title});
  final String? initialType;

  /// Admin only: one traffic manager's supervisors (null = all of them).
  final int? managerId;

  /// Admin only: replaces the page title (e.g. the manager's name).
  final String? title;

  @override
  State<TmPendingWorkScreen> createState() => _TmPendingWorkScreenState();
}

class _TmPendingWorkScreenState extends State<TmPendingWorkScreen> {
  late String? _type = widget.initialType;
  int? _cityId;
  late final _cubit = RemoteCubit<Json>(() => tmApi.pendingWork(type: _type, cityId: _cityId, managerId: widget.managerId))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set(VoidCallback change) {
    setState(change);
    _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: widget.title ?? tr(context, 'شغل المشرفين', "Supervisors' work"),
      subtitle: tr(context, 'المتعلّق عند كل مشرف وتقرير شغله', 'What waits at each supervisor, and his report'),
      body: OpsRemoteList<Json>(
        cubit: _cubit,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
        builder: (context, d) {
          final sups = d.objs('supervisors');
          final byType = d.obj('byType');
          return [
            OpsCard(
              dark: true,
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d.integer('total')}', style: TextStyle(color: onDark, fontSize: 32, fontWeight: FontWeight.w800, height: 1)),
                    const SizedBox(height: 4),
                    Text(tr(context, 'عملية مستنية قرار مشرفينك', 'items waiting for your supervisors'),
                        style: TextStyle(color: onDarkMuted, fontSize: 13)),
                  ]),
                ),
                Icon(Icons.hourglass_top_rounded, color: onDark, size: 30),
              ]),
            ),
            TmCityFilter(cityId: _cityId, onChanged: (id) => _set(() => _cityId = id)),
            OpsChips(chips: [
              OpsChipData(tr(context, 'كل الأقسام', 'All departments'), selected: _type == null, onTap: () => _set(() => _type = null)),
              for (final t in tmTypes)
                OpsChipData(tmTypeLabel(context, t),
                    selected: _type == t, count: byType[t] as int?, onTap: () => _set(() => _type = t)),
            ]),
            if (sups.isEmpty)
              OpsEmpty(icon: Icons.groups_outlined, text: tr(context, 'مفيش مشرفين هنا', 'No supervisors here'))
            else
              for (final s in sups) _SupervisorPendingCard(s: s, onBack: _cubit.load),
          ];
        },
      ),
    );
  }
}

class _SupervisorPendingCard extends StatelessWidget {
  const _SupervisorPendingCard({required this.s, required this.onBack});
  final Json s;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final pending = s.integer('pending');
    final over = s.integer('over24h');
    final oldest = s.date('oldestSince');
    final subs = s.obj('bySub');
    final small = TextStyle(fontSize: 12, color: AppColors.textSecondary);
    return OpsCard(
      onTap: () async {
        await pushPage<void>(context, TmSupervisorWorkScreen(supervisorId: s.integer('id'), name: s.str('name')));
        onBack();
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsAvatar(name: s.str('name'), image: s.strOrNull('image'), size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.str('name'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text(
                [tmTypeLabel(context, s.str('type')), s.str('areasText').isNotEmpty ? supervisorAreasShort(s.str('areasText'), arabic: isArabic(context)) : s.str('governorate')].where((x) => x.isNotEmpty).join(' · '),
                style: small,
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('$pending',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: pending == 0 ? AppColors.success : (over > 0 ? AppColors.danger : AppColors.warningDark))),
            Text(tr(context, 'متعلّق عنده', 'waiting'), style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ]),
          Icon(Icons.chevron_left, color: AppColors.textMuted),
        ]),
        if (s.flag('suspended') || !s.flag('distributed') || subs.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (s.flag('suspended')) OpsBadge(tr(context, 'موقوف', 'Suspended'), tone: OpsTone.danger),
            if (!s.flag('distributed')) OpsBadge(tr(context, 'لسه متوزّعش', 'Not distributed'), tone: OpsTone.warning),
            for (final e in subs.entries) OpsBadge('${tmWorkSubLabel(context, e.key)}: ${e.value}', tone: OpsTone.info),
          ]),
        ],
        if (oldest != null) ...[
          const SizedBox(height: 6),
          Text(
            [
              tr(context, 'أقدم عملية من ${tmWaitedFor(context, oldest)}', 'Oldest waiting ${tmWaitedFor(context, oldest)}'),
              if (over > 0) tr(context, '$over عدّى عليها أكتر من 24 ساعة', '$over over 24 hours'),
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: over > 0 ? AppColors.danger : AppColors.textSecondary),
          ),
        ],
      ]),
    );
  }
}

/// What a waiting item is (server `sub`).
String tmWorkSubLabel(BuildContext context, String sub) => switch (sub) {
      'ad' => tr(context, 'إعلان جديد', 'New ad'),
      'used_ad' => tr(context, 'إعلان مستعمل', 'Used ad'),
      'wasalny' => tr(context, 'طلب وصلني', 'Wasalny request'),
      'service' => tr(context, 'طلب خدمة', 'Service request'),
      'merchant' => tr(context, 'تسجيل تاجر', 'Merchant sign-up'),
      'merchant_product' => tr(context, 'منتج تاجر', 'Merchant product'),
      'courier' => tr(context, 'طلب انضمام مندوب', 'Courier join request'),
      'courier_docs' => tr(context, 'مستندات مندوب', 'Courier documents'),
      'ride' => tr(context, 'مشوار وصلني', 'Wasalny ride'),
      'provider_app' => tr(context, 'طلب انضمام مقدم خدمة', 'Provider join request'),
      'wasalny_provider_app' => tr(context, 'طلب انضمام وصلني', 'Wasalny join request'),
      _ => sub,
    };

/// "3 ساعات" / "2 يوم" since [since].
String tmWaitedFor(BuildContext context, DateTime since) {
  final d = DateTime.now().difference(since);
  if (d.inMinutes < 60) return tr(context, '${d.inMinutes.clamp(0, 59)} دقيقة', '${d.inMinutes.clamp(0, 59)} min');
  if (d.inHours < 24) return tr(context, '${d.inHours} ساعة', '${d.inHours} h');
  return tr(context, '${d.inDays} يوم', '${d.inDays} d');
}
