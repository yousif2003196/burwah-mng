import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// My decisions (DecisionLog.png): filters by type, grouped by day, each
/// with its type, details and review time. The log is never deleted.
/// [supervisorId] lets the traffic manager open a supervisor's log.
class DecisionLogScreen extends StatefulWidget {
  const DecisionLogScreen({super.key, this.supervisorId, this.title});
  final int? supervisorId;
  final String? title;

  @override
  State<DecisionLogScreen> createState() => _DecisionLogScreenState();
}

class _DecisionLogScreenState extends State<DecisionLogScreen> {
  String _type = 'all';
  final _items = <DecisionEntry>[];
  int _page = 1;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || (!reset && !_hasMore)) return;
    if (reset) {
      _page = 1;
      _hasMore = true;
      _items.clear();
      _error = null;
    }
    setState(() => _loading = true);
    final result = await csRepo.decisions(type: _type == 'all' ? null : _type, supervisorId: widget.supervisorId, page: _page);
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.fold((f) => _error = f.message, (p) {
        _items.addAll(p.items);
        _hasMore = p.hasMore;
        _page++;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final types = {
      'all': tr(context, 'الكل', 'All'),
      'join': tr(context, 'الانضمام', 'Joining'),
      'trips': tr(context, 'إلغاء رحلات', 'Trip cancellations'),
      'zones': tr(context, 'النطاقات', 'Zones'),
      'assign': tr(context, 'الإسناد', 'Assignment'),
      'support': tr(context, 'الدعم والبث', 'Support & broadcast'),
      'cash': tr(context, 'العهدة', 'Cash'),
    };
    final groups = <String, List<DecisionEntry>>{};
    for (final e in _items) {
      groups.putIfAbsent(dateOf(e.createdAt), () => []).add(e);
    }
    return OpsPage(
      title: widget.title ?? tr(context, 'سجل قراراتي', 'My decisions'),
      subtitle: tr(context, 'السجل مش بيتمسح', 'The log is never deleted'),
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
                for (final e in types.entries)
                  OpsChipData(e.value, selected: _type == e.key, onTap: () {
                    setState(() => _type = e.key);
                    _load(reset: true);
                  }),
              ]),
              if (_error != null && _items.isEmpty)
                OpsErrorView(message: _error!, onRetry: () => _load(reset: true))
              else if (!_loading && _items.isEmpty)
                OpsEmpty(icon: Icons.history, text: tr(context, 'مفيش قرارات', 'No decisions')),
              for (final g in groups.entries) ...[
                OpsSectionTitle(g.key),
                OpsCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Column(children: [
                    for (final e in g.value)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          OpsBadge(types[e.type] ?? e.type),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(e.subject, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                              if (e.details.isNotEmpty)
                                Text(e.details, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                              Text(
                                [
                                  timeOf(e.createdAt),
                                  if (e.reviewSeconds != null)
                                    tr(context, 'وقت المراجعة ${_duration(e.reviewSeconds!)}', 'Review time ${_duration(e.reviewSeconds!)}'),
                                ].join(' · '),
                                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                  ]),
                ),
              ],
              if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            ],
          ),
        ),
      ),
    );
  }

  static String _duration(int s) => s < 60 ? '${s}s' : '${s ~/ 60}:${twoDigits(s % 60)}';
}
