import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_override_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart' show TmKindInfo;
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_manager_filter.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_requests_common.dart';

/// All requests tab (TM_AllRequests.png): what the manager's supervisors held
/// or rejected and is waiting for his decision, or what he already decided.
/// Buttons: accept, redirect, another action (TM_Override).
class TmAllRequestsScreen extends StatefulWidget {
  const TmAllRequestsScreen({super.key, this.onWaitingCount, this.managerId});

  /// الأدمن بس: يفتح الشاشة على مشرفين مدير حركة واحد (من غيره = كل المشرفين).
  final int? managerId;

  /// The waiting count for the tab badge, reported after each load.
  final ValueChanged<int>? onWaitingCount;

  @override
  State<TmAllRequestsScreen> createState() => _TmAllRequestsScreenState();
}

class _TmAllRequestsScreenState extends State<TmAllRequestsScreen> {
  bool _decided = false;
  String? _kind;
  int? _waiting;
  Json _byKind = const {};
  late int? _managerId = widget.managerId;
  bool _admin = false;
  late final RemoteCubit<Json> _cubit = RemoteCubit<Json>(_loader)..load();

  @override
  void initState() {
    super.initState();
    TmKindInfo.load().then((info) {
      if (mounted && info.isAdmin) setState(() => _admin = true);
    }).catchError((_) {});
  }

  TmResult<Json> _loader() async {
    final result = await tmApi.requests(tab: _decided ? 'decided' : 'waiting', kind: _kind, managerId: _managerId);
    result.fold((_) {}, (data) {
      if (!_decided && _kind == null && _managerId == widget.managerId) {
        final counts = data.obj('counts');
        final count = counts.integer('all');
        widget.onWaitingCount?.call(count);
        if (mounted) {
          setState(() {
            _waiting = count;
            _byKind = counts.obj('byKind');
          });
        }
      }
    });
    return result;
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set({bool? decided, String? kind, bool clearKind = false}) {
    setState(() {
      if (decided != null) _decided = decided;
      if (clearKind) _kind = null;
      if (kind != null) _kind = kind;
    });
    _cubit.load();
  }

  Future<void> _accept(Json item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(c, 'قبول «${item.str('title')}»؟', 'Accept "${item.str('title')}"?')),
        content: Text(tr(c, 'هيتقبل بدل قرار المشرف، والمشرف هيوصله إشعار.',
            'It will be accepted instead of the supervisor\'s decision; the supervisor is notified.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr(c, 'رجوع', 'Back'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(c, 'قبول', 'Accept'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = await tmRun(context, () => tmApi.override(item.tmKind, item.tmItemId, action: 'accept'));
    if (done) _cubit.load();
  }

  Future<void> _override(Json item, {String? action}) async {
    final done = await pushPage<bool>(context, TmOverrideScreen(item: item, initialAction: action));
    if (done == true) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsRemoteList<Json>(
      cubit: _cubit,
      header: [
        TmManagerFilter(
          managerId: _managerId,
          onChanged: (id, _) {
            setState(() {
              _managerId = id;
              _waiting = null;
              _byKind = const {};
            });
            _cubit.load();
          },
        ),
        OpsSegmented(
          labels: _admin
              ? [
                  _waiting == null
                      ? tr(context, 'مستني قرار', 'Awaiting a decision')
                      : tr(context, 'مستني قرار · $_waiting', 'Awaiting a decision · $_waiting'),
                  tr(context, 'قرارات مديرين الحركة', "Managers' decisions"),
                ]
              : [
                  _waiting == null
                      ? tr(context, 'بانتظار قرارك', 'Awaiting you')
                      : tr(context, 'بانتظار قرارك · $_waiting', 'Awaiting you · $_waiting'),
                  tr(context, 'اتخذت فيها قرار', 'Decided'),
                ],
          index: _decided ? 1 : 0,
          onChanged: (i) => _set(decided: i == 1),
        ),
        const SizedBox(height: 12),
        OpsChips(chips: [
          OpsChipData(tr(context, 'الكل', 'All'), selected: _kind == null, onTap: () => _set(clearKind: true)),
          for (final k in tmKinds)
            OpsChipData(tmKindFilterLabel(context, k),
                selected: _kind == k,
                count: _decided || _kind != null ? null : _byKind.intOrNull(k),
                onTap: () => _set(kind: k)),
        ]),
        if (!_decided)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _admin
                  ? tr(context,
                      'كل اللي أي مشرف رفضه أو علّقه (آخر 30 يوم) ولسه مدير الحركة ما خدش فيه قرار. تقدر تاخد القرار بنفسك من هنا.',
                      'Everything any supervisor rejected or held (last 30 days) that no manager decided yet. You can decide it here.')
                  : tr(context, 'كل اللي مشرفينك رفضوه أو علّقوه بيوصل هنا بسببه',
                      'Everything your supervisors rejected or held arrives here with its reason'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
      ],
      builder: (context, data) {
        final items = data.objs('items');
        if (items.isEmpty) {
          return [
            OpsEmpty(
              icon: _decided ? Icons.history : Icons.task_alt,
              text: _decided
                  ? (_admin
                      ? tr(context, 'مفيش قرارات لمديرين الحركة لسه', 'No manager decisions yet')
                      : tr(context, 'لسه ما خدتش قرارات', 'No decisions yet'))
                  : (_admin
                      ? tr(context, 'مفيش حاجة معلّقة أو مرفوضة مستنية قرار دلوقتي', 'Nothing held or rejected is waiting now')
                      : tr(context, 'مفيش طلبات مستنية قرارك', 'Nothing is waiting for you')),
            ),
          ];
        }
        if (_decided) return [for (final i in items) TmDecisionCard(item: i)];
        return [
          for (final i in items)
            TmRequestCard(item: i, actions: [
              OpsButton(label: tr(context, 'قبول', 'Accept'), onPressed: () => _accept(i)),
              OpsButton(
                label: tr(context, 'إعادة توجيه', 'Redirect'),
                kind: OpsButtonKind.tonal,
                onPressed: () => _override(i, action: 'redirect'),
              ),
              OpsButton(
                label: tr(context, 'إجراء تاني', 'Other action'),
                kind: OpsButtonKind.outline,
                onPressed: () => _override(i),
              ),
            ]),
        ];
      },
    );
  }
}
