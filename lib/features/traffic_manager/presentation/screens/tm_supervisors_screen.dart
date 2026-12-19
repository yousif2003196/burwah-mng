import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_add_request_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_add_supervisor_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_detail_screen.dart';

/// Supervisors tab (TM_Supervisors.png): count + add, search, type filters
/// with counts, one card per supervisor (status dot, type, cities). The ones
/// not distributed yet come first with a «توزيع» button.
class TmSupervisorsScreen extends StatefulWidget {
  const TmSupervisorsScreen({super.key});

  @override
  State<TmSupervisorsScreen> createState() => _TmSupervisorsScreenState();
}

class _TmSupervisorsScreenState extends State<TmSupervisorsScreen> {
  String _type = 'all';
  String _status = 'all';
  String _q = '';
  Timer? _debounce;

  /// أنواع المشرفين اللي من اختصاصه (حسب نوع مدير الحركة).
  List<String> _types = tmTypes;

  /// الأدمن: بيضيف المشرف على طول (من غير طلب للمدير التنفيذي).
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    TmKindInfo.load(refresh: true).then((info) {
      if (mounted) {
        setState(() {
          _types = tmTypes.where(info.handles).toList();
          _admin = info.isAdmin;
        });
      }
    }, onError: (_) {});
  }
  late final RemoteCubit<Json> _cubit = RemoteCubit<Json>(_loader)..load();

  TmResult<Json> _loader() => tmApi.supervisors(
        type: _type == 'all' ? null : _type,
        status: _status == 'all' ? null : _status,
        q: _q.isEmpty ? null : _q,
      );

  @override
  void dispose() {
    _debounce?.cancel();
    _cubit.close();
    super.dispose();
  }

  void _reload() => _cubit.reloadWith(_loader);

  Future<void> _add() async {
    // الأدمن بيضيف على طول. مدير الحركة مبقاش بينشئ حسابات: بيبعت طلب للمدير التنفيذي.
    final ok = await pushPage<bool>(
      context,
      _admin ? const TmAddSupervisorScreen(asAdmin: true) : const TmAddRequestScreen(),
    );
    if (ok == true) _reload();
  }

  Future<void> _open(Json s) async {
    await pushPage<void>(context, TmSupervisorDetailScreen(supervisorId: s.integer('id')));
    _reload();
  }

  Future<void> _distribute(Json s) async {
    final ok = await pushPage<bool>(context, TmAddSupervisorScreen(supervisor: s));
    if (ok == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<Json>, RemoteState<Json>>(
      bloc: _cubit,
      builder: (context, _) => _list(context),
    );
  }

  Widget _list(BuildContext context) {
    final counts = _cubit.data?.obj('counts') ?? const <String, dynamic>{};
    final byType = counts.obj('byType');
    return OpsRemoteList<Json>(
      cubit: _cubit,
      header: [
        OpsCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(context, 'المشرفين', 'Supervisors'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text(tr(context, '${counts.integer('total')} مشرف', '${counts.integer('total')} supervisors'),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ]),
            ),
            SizedBox(
              width: 120,
              child: OpsButton(
                label: _admin ? tr(context, 'إضافة مشرف', 'Add') : tr(context, 'طلب مشرف', 'Request'),
                icon: Icons.person_add_alt,
                height: 42,
                onPressed: _add,
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        OpsSearchField(
          hint: tr(context, 'ابحث باسم المشرف أو الموبايل أو الإيميل', 'Search by name, phone or email'),
          onChanged: (text) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 450), () {
              _q = text.trim();
              _reload();
            });
          },
        ),
        const SizedBox(height: 10),
        OpsChips(chips: [
          OpsChipData(tr(context, 'الكل', 'All'), count: counts.intOrNull('total'), selected: _type == 'all', onTap: () {
            setState(() => _type = 'all');
            _reload();
          }),
          for (final t in _types)
            OpsChipData(tmTypeLabel(context, t), count: byType.intOrNull(t), selected: _type == t, onTap: () {
              setState(() => _type = t);
              _reload();
            }),
        ]),
        OpsChips(chips: [
          for (final e in {
            'all': tr(context, 'كل الحالات', 'Any status'),
            'active': tr(context, 'نشط', 'Active'),
            'suspended': tr(context, 'معلّق', 'Suspended'),
            'undistributed': tr(context, 'غير موزّع', 'Not distributed'),
          }.entries)
            OpsChipData(e.value,
                count: e.key == 'all' ? null : counts.intOrNull(e.key),
                selected: _status == e.key, onTap: () {
              setState(() => _status = e.key);
              _reload();
            }),
        ]),
      ],
      builder: (context, data) {
        final items = data.objs('items');
        if (items.isEmpty) {
          return [OpsEmpty(icon: Icons.groups_outlined, text: tr(context, 'مفيش مشرفين', 'No supervisors'))];
        }
        return [for (final s in items) _SupervisorCard(s: s, onTap: () => _open(s), onDistribute: () => _distribute(s))];
      },
    );
  }
}

class _SupervisorCard extends StatelessWidget {
  const _SupervisorCard({required this.s, required this.onTap, required this.onDistribute});
  final Json s;
  final VoidCallback onTap;
  final VoidCallback onDistribute;

  @override
  Widget build(BuildContext context) {
    final status = s.str('status');
    final color = tmStatusColor(s);
    final perms = s.strs('permissions');
    return OpsCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpsAvatar(name: s.str('name'), image: s.strOrNull('image'), dot: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.str('name'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
              // كل محافظات المشرف (أكتر من 3: شارة «نطاق واسع»)، والتفاصيل في صفحته.
              SupervisorAreasSummary(s.str('areasText'), fallback: tmCities(context, s)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            OpsBadge(tmTypeLabel(context, s.str('type')), tone: OpsTone.info),
            const SizedBox(height: 4),
            Text(tmStatusText(context, s), style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600)),
          ]),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(tr(context, '${perms.length} صلاحيات', '${perms.length} permissions'), icon: Icons.verified_user_outlined),
          if (s.flag('isFollowing')) OpsBadge(tr(context, 'تبعك', 'Reports to you'), tone: OpsTone.success),
        ]),
        if (status == 'suspended') ...[
          const SizedBox(height: 10),
          OpsNote(tmSuspensionText(context, s.date('suspendedUntil')), tone: OpsTone.warning, margin: EdgeInsets.zero),
        ],
        if (status == 'undistributed') ...[
          const SizedBox(height: 10),
          OpsButton(
            label: tr(context, 'توزيع على المدن', 'Distribute to cities'),
            icon: Icons.map_outlined,
            kind: OpsButtonKind.tonal,
            height: 40,
            onPressed: onDistribute,
          ),
        ],
      ]),
    );
  }
}
