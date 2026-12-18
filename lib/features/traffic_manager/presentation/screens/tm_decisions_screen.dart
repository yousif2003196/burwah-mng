import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_override_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_requests_common.dart';

/// Supervisors' decisions (TM_Decisions.png), opened from the Home summary:
/// held / rejected items still waiting for the manager, plus his own log.
/// Buttons: confirm, change the action, redirect.
///
/// Accepted items go live at once and never need the manager, so the server
/// lists only held and rejected ones; "approved" from Home opens the held tab.
class TmDecisionsScreen extends StatefulWidget {
  const TmDecisionsScreen({super.key, this.initialStatus, this.focusItemId});

  /// approved | held | rejected (from the Home cards).
  final String? initialStatus;

  /// From a notification about one of my decisions: the item it was on comes
  /// first in "my decisions", outlined.
  final int? focusItemId;

  @override
  State<TmDecisionsScreen> createState() => _TmDecisionsScreenState();
}

class _TmDecisionsScreenState extends State<TmDecisionsScreen> {
  /// held | rejected | mine
  late String _tab = switch (widget.initialStatus) { 'rejected' => 'rejected', 'mine' => 'mine', _ => 'held' };
  String? _kind;
  Json _counts = const {};
  late final RemoteCubit<Json> _cubit = RemoteCubit<Json>(_loader)..load();

  TmResult<Json> _loader() async {
    if (_tab == 'mine') return tmApi.decisions(kind: _kind);
    final result = await tmApi.requests(kind: _kind, status: _tab);
    result.fold((_) {}, (data) {
      if (mounted) setState(() => _counts = data.obj('counts'));
    });
    return result;
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _setTab(String tab) {
    setState(() => _tab = tab);
    _cubit.load();
  }

  void _setKind(String? kind) {
    setState(() => _kind = kind);
    _cubit.load();
  }

  Future<void> _confirm(Json item) async {
    final ok = await tmRun(context, () => tmApi.override(item.tmKind, item.tmItemId, action: 'confirm'));
    if (ok) _cubit.load();
  }

  Future<void> _override(Json item, {String? action}) async {
    final done = await pushPage<bool>(context, TmOverrideScreen(item: item, initialAction: action));
    if (done == true) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    String withCount(String label, String key) => _counts.containsKey(key) ? '$label · ${_counts.integer(key)}' : label;
    const tabs = ['held', 'rejected', 'mine'];
    return OpsPage(
      title: tr(context, 'قرارات المشرفين', 'Supervisors\' decisions'),
      subtitle: tr(context, 'كل مشرفينك · آخر 30 يوم', 'All your supervisors · last 30 days'),
      body: OpsRemoteList<Json>(
        cubit: _cubit,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        header: [
          if (widget.initialStatus == 'approved')
            OpsNote(tr(context, 'اللي المشرفين قبلوه بيتنشر على طول ومش محتاج قرارك. هنا المعلّق والمرفوض.',
                'What supervisors accept goes live and needs nothing from you. Held and rejected items are here.')),
          OpsSegmented(
            labels: [
              withCount(tr(context, 'اتعلّقت', 'Held'), 'held'),
              withCount(tr(context, 'اترفضت', 'Rejected'), 'rejected'),
              tr(context, 'قراراتي', 'My decisions'),
            ],
            index: tabs.indexOf(_tab),
            onChanged: (i) => _setTab(tabs[i]),
          ),
          const SizedBox(height: 12),
          OpsChips(chips: [
            OpsChipData(tr(context, 'الكل', 'All'), selected: _kind == null, onTap: () => _setKind(null)),
            for (final k in tmKinds)
              OpsChipData(tmKindFilterLabel(context, k), selected: _kind == k, onTap: () => _setKind(k)),
          ]),
        ],
        builder: (context, data) {
          final items = data.objs('items');
          if (items.isEmpty) {
            return [OpsEmpty(icon: Icons.task_alt, text: tr(context, 'مفيش عناصر هنا', 'Nothing here'))];
          }
          if (_tab == 'mine') {
            final focus = widget.focusItemId;
            return [
              for (final i in focusFirst(items, focus, (j) => j.tmItemId))
                TmDecisionCard(item: i, focused: focus != null && i.tmItemId == focus),
            ];
          }
          return [
            for (final i in items)
              TmRequestCard(item: i, bySupervisor: false, actions: [
                OpsButton(
                  label: tr(context, 'تأكيد القرار', 'Confirm'),
                  kind: OpsButtonKind.tonal,
                  onPressed: () => _confirm(i),
                ),
                OpsButton(
                  label: tr(context, 'تعديل الإجراء', 'Change'),
                  kind: OpsButtonKind.warning,
                  onPressed: () => _override(i),
                ),
                OpsButton(
                  label: tr(context, 'إعادة توجيه', 'Redirect'),
                  onPressed: () => _override(i, action: 'redirect'),
                ),
              ]),
          ];
        },
      ),
    );
  }
}
