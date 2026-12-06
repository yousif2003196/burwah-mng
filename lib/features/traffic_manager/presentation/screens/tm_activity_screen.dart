import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_detail_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

/// Every action the manager's supervisors took (approved / held / rejected /
/// deleted / other) from all departments, newest first, 50 a page.
/// Opened from the home "today" cards, the flowchart, a supervisor's profile
/// and a `tm_supervisor_action` notification.
class TmActivityScreen extends StatefulWidget {
  const TmActivityScreen({
    super.key,
    this.initialOutcome,
    this.initialType,
    this.supervisorId,
    this.supervisorName,
    this.initialDays = 7,
    this.cityId,
  });

  final String? initialOutcome;
  final String? initialType;
  final int? supervisorId;
  final String? supervisorName;
  final int initialDays;
  final int? cityId;

  @override
  State<TmActivityScreen> createState() => _TmActivityScreenState();
}

class _TmActivityScreenState extends State<TmActivityScreen> {
  static const _dayOptions = [1, 7, 30];

  late String? _outcome = widget.initialOutcome;
  late String? _type = widget.initialType;
  late int _days = _dayOptions.contains(widget.initialDays) ? widget.initialDays : 7;
  late int? _cityId = widget.cityId;
  String _search = '';
  Timer? _debounce;

  final _items = <Json>[];
  Map<String, dynamic> _counts = const {};
  Map<String, dynamic> _byType = const {};
  int _page = 1;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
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
    final result = await tmApi.activity(
      outcome: _outcome,
      type: _type,
      supervisorId: widget.supervisorId,
      cityId: _cityId,
      days: _days,
      search: _search.isEmpty ? null : _search,
      page: _page,
    );
    // A newer filter started while this page was loading.
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      result.fold((f) => _error = f.message, (d) {
        _items.addAll(d.objs('items'));
        _counts = d.obj('counts');
        _byType = d.obj('byType');
        _hasMore = d.flag('hasMore');
        _page++;
      });
    });
  }

  void _set({String? outcome, String? type, int? days, bool clearOutcome = false, bool clearType = false}) {
    setState(() {
      if (outcome != null || clearOutcome) _outcome = outcome;
      if (type != null || clearType) _type = type;
      if (days != null) _days = days;
    });
    _load(reset: true);
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _search = value.trim();
      _load(reset: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.supervisorName;
    return OpsPage(
      title: name == null ? tr(context, 'نشاط المشرفين', "Supervisors' activity") : tr(context, 'نشاط $name', "$name's activity"),
      subtitle: tr(context, 'كل قرارات المشرفين التابعين ليك', 'Every decision of your supervisors'),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _load();
          return false;
        },
        child: BrandRefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
            children: [
              OpsSegmented(
                labels: [
                  tr(context, 'النهارده', 'Today'),
                  tr(context, '7 أيام', '7 days'),
                  tr(context, '30 يوم', '30 days'),
                ],
                index: _dayOptions.indexOf(_days),
                onChanged: (i) => _set(days: _dayOptions[i]),
              ),
              OpsChips(chips: [
                OpsChipData(tmOutcomeLabel(context, 'all'),
                    selected: _outcome == null, count: _counts['all'] as int?, onTap: () => _set(clearOutcome: true)),
                for (final o in tmOutcomes)
                  OpsChipData(tmOutcomeLabel(context, o),
                      selected: _outcome == o, count: _counts[o] as int?, onTap: () => _set(outcome: o)),
              ]),
              if (widget.supervisorId == null) ...[
                TmCityFilter(
                  cityId: _cityId,
                  onChanged: (id) {
                    setState(() => _cityId = id);
                    _load(reset: true);
                  },
                ),
                OpsChips(chips: [
                  OpsChipData(tr(context, 'كل الأقسام', 'All departments'),
                      selected: _type == null, onTap: () => _set(clearType: true)),
                  for (final t in tmTypes)
                    OpsChipData(tmTypeLabel(context, t),
                        selected: _type == t, count: _byType[t] as int?, onTap: () => _set(type: t)),
                ]),
              ],
              OpsSearchField(
                hint: tr(context, 'بحث بالعنصر أو المشرف أو الرقم', 'Search by item, supervisor or number'),
                onChanged: _onSearch,
              ),
              if (_error != null && _items.isEmpty)
                OpsErrorView(message: _error!, onRetry: () => _load(reset: true))
              else if (!_loading && _items.isEmpty)
                OpsEmpty(icon: Icons.fact_check_outlined, text: tr(context, 'مفيش إجراءات في الفترة دي', 'No actions in this period')),
              ..._grouped(context),
              if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _grouped(BuildContext context) {
    final groups = <String, List<Json>>{};
    for (final e in _items) {
      groups.putIfAbsent(dateOf(e.date('createdAt')), () => []).add(e);
    }
    return [
      for (final g in groups.entries) ...[
        OpsSectionTitle(g.key),
        for (final e in g.value)
          TmActivityCard(
            item: e,
            showSupervisor: widget.supervisorId == null,
          ),
      ],
    ];
  }
}

/// One supervisor action: outcome badge, department, item, reason, who and when.
class TmActivityCard extends StatelessWidget {
  const TmActivityCard({super.key, required this.item, this.showSupervisor = true});

  final Json item;
  final bool showSupervisor;

  @override
  Widget build(BuildContext context) {
    final outcome = tmOutcomeOf(item);
    final kind = item.str('kindAr');
    final supervisorId = item.intOrNull('supervisorId');
    return OpsCard(
      onTap: showSupervisor && supervisorId != null
          ? () => pushPage<void>(context, TmSupervisorDetailScreen(supervisorId: supervisorId))
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(tmOutcomeLabel(context, outcome), tone: tmOutcomeTone(outcome)),
          if (kind.isNotEmpty) ...[const SizedBox(width: 6), OpsBadge(kind, tone: OpsTone.info)],
          const Spacer(),
          Text(timeOf(item.date('createdAt')), style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ]),
        const SizedBox(height: 8),
        Text(item.str('subject'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        if (item.str('details').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(item.str('details'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ],
        if (showSupervisor) ...[
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.person_outline, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                [item.str('supervisorName'), item.str('supervisorTypeAr')].where((s) => s.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
            Icon(Icons.chevron_left, size: 18, color: AppColors.textMuted),
          ]),
        ],
      ]),
    );
  }
}
