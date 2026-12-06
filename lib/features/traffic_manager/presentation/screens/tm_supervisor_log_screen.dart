import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart' show tmOutcomeOf;

/// A supervisor's action log (TM_SupLog.png): filters, grouped by day,
/// 50 per page from the server, never deleted.
class TmSupervisorLogScreen extends StatefulWidget {
  const TmSupervisorLogScreen({super.key, required this.supervisorId, required this.name});
  final int supervisorId;
  final String name;

  @override
  State<TmSupervisorLogScreen> createState() => _TmSupervisorLogScreenState();
}

/// Filter of a log action key (accept / hold / reject), from the key's wording.
String? tmLogKind(String key) => switch (tmOutcomeOf({'action': key})) {
      'rejected' => 'reject',
      'held' => 'hold',
      'approved' => 'accept',
      'deleted' => 'delete',
      _ => null,
    };

class _TmSupervisorLogScreenState extends State<TmSupervisorLogScreen> {
  String _filter = 'all';
  final _items = <Json>[];
  int _page = 1;
  int _total = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || !_hasMore)) return;
    final request = ++_request;
    if (reset) {
      _page = 1;
      _hasMore = true;
      _items.clear();
      _error = null;
    }
    setState(() => _loading = true);
    final outcome = _filter == 'all' || _filter == 'edited' ? null : _filter;
    final result = await tmApi.supervisorLog(widget.supervisorId, page: _page, outcome: outcome);
    // A newer filter started while this page was loading.
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      result.fold((f) => _error = f.message, (d) {
        _items.addAll(d.objs('items'));
        _total = d.integer('total');
        _hasMore = d.flag('hasMore');
        _page++;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final filters = {
      'all': tr(context, 'الكل', 'All'),
      'approved': tr(context, 'قبول', 'Accepted'),
      'held': tr(context, 'تعليق', 'Held'),
      'rejected': tr(context, 'رفض', 'Rejected'),
      'deleted': tr(context, 'حذف', 'Deleted'),
      'edited': tr(context, 'اتعدّل', 'Overridden'),
    };
    // The outcome filters run on the server (paged); "overridden" is read from the loaded lines.
    final shown = _filter == 'edited' ? _items.where((e) => e.obj('overridden').isNotEmpty).toList() : _items;
    final groups = <String, List<Json>>{};
    for (final e in shown) {
      groups.putIfAbsent(dateOf(e.date('createdAt')), () => []).add(e);
    }
    return OpsPage(
      title: tr(context, 'سجل إجراءات ${widget.name}', '${widget.name}\'s log'),
      subtitle: tr(context, '$_total إجراء · السجل مش بيتمسح', '$_total actions · never deleted'),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _load();
          return false;
        },
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
            children: [
              OpsChips(chips: [
                for (final e in filters.entries)
                  OpsChipData(e.value, selected: _filter == e.key, onTap: () {
                    setState(() => _filter = e.key);
                    _load(reset: true);
                  }),
              ]),
              if (_error != null && _items.isEmpty)
                OpsErrorView(message: _error!, onRetry: () => _load(reset: true))
              else if (!_loading && shown.isEmpty)
                OpsEmpty(icon: Icons.history, text: tr(context, 'مفيش إجراءات', 'No actions')),
              for (final g in groups.entries) ...[
                OpsSectionTitle(g.key),
                OpsCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(children: [for (final e in g.value) TmLogLine(item: e)]),
                ),
                const SizedBox(height: 10),
              ],
              if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            ],
          ),
        ),
      ),
    );
  }
}

/// One log line: colored dot by kind, subject, details and time.
class TmLogLine extends StatelessWidget {
  const TmLogLine({super.key, required this.item});
  final Json item;

  @override
  Widget build(BuildContext context) {
    final color = switch (tmOutcomeOf(item)) {
      'rejected' => AppColors.danger,
      'held' => AppColors.warningDark,
      'approved' => AppColors.success,
      'deleted' => AppColors.ink,
      _ => AppColors.textMuted,
    };
    final overridden = item.obj('overridden');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.str('subject'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            if (item.str('details').isNotEmpty)
              Text(item.str('details'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (overridden.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OpsBadge(
                  tr(context, 'اتعدّل بواسطتك: ${_overrideAr(overridden.str('action'))}',
                      'Overridden by you: ${overridden.str('action')}'),
                  tone: OpsTone.info,
                ),
              ),
          ]),
        ),
        const SizedBox(width: 8),
        Text(timeOf(item.date('createdAt')), style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
      ]),
    );
  }
}

String _overrideAr(String action) => switch (action) {
      'confirm' => 'تأكيد القرار',
      'accept' => 'قبول',
      'reject' => 'رفض نهائي',
      'redirect' => 'إعادة توجيه',
      _ => action,
    };
