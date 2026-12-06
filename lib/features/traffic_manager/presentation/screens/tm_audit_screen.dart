import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

/// Audit log (TM_Audit.png): every action on the manager's account. Read
/// only: nothing here can be edited or deleted, and the head supervisor
/// sees the same log.
class TmAuditScreen extends StatefulWidget {
  const TmAuditScreen({super.key});

  @override
  State<TmAuditScreen> createState() => _TmAuditScreenState();
}

class _TmAuditScreenState extends State<TmAuditScreen> {
  static const _filters = {
    'all': ('الكل', 'All', <String>[]),
    'supervisors': ('المشرفين', 'Supervisors', ['tm_supervisor', 'boss_deletion']),
    'decisions': ('القرارات', 'Decisions', ['tm_override', 'tm_decision', 'tm_redirect']),
    'broadcast': ('البث والرسائل', 'Broadcasts', ['tm_broadcast', 'tm_directive']),
    'complaints': ('الشكاوى', 'Complaints', ['tm_complaint', 'tm_escalation', 'tm_summon']),
  };

  final _items = <Json>[];
  String _filter = 'all';
  String _q = '';
  int _page = 1;
  int _total = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;
  Timer? _debounce;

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
    if (_loading || (!reset && !_hasMore)) return;
    if (reset) {
      _page = 1;
      _hasMore = true;
      _items.clear();
      _error = null;
    }
    setState(() => _loading = true);
    final result = await tmApi.audit(page: _page, q: _q);
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.fold((f) => _error = f.message, (data) {
        _items.addAll(data.objs('items'));
        _total = data.integer('total');
        _hasMore = data.flag('hasMore');
        _page++;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefixes = _filters[_filter]!.$3;
    final shown = prefixes.isEmpty
        ? _items
        : _items.where((i) => prefixes.any(i.str('action').startsWith)).toList();
    return OpsPage(
      title: tr(context, 'السجل الرقابي', 'Audit log'),
      subtitle: tr(context, '$_total إجراء · مش بيتمسح', '$_total actions · never deleted'),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 300) _load();
          return false;
        },
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
            children: [
              OpsSearchField(
                hint: tr(context, 'دوّر في السجل', 'Search the log'),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 400), () {
                    _q = v.trim();
                    _load(reset: true);
                  });
                },
              ),
              const SizedBox(height: 10),
              OpsChips(chips: [
                for (final e in _filters.entries)
                  OpsChipData(tr(context, e.value.$1, e.value.$2), selected: _filter == e.key, onTap: () => setState(() => _filter = e.key)),
              ]),
              OpsNote(tr(context, 'السجل ده للقراءة بس، والمدير التنفيذي بيشوفه.', 'Read only. The executive manager sees this log.')),
              if (_error != null && _items.isEmpty)
                OpsErrorView(message: _error!, onRetry: () => _load(reset: true))
              else if (shown.isEmpty && !_loading)
                OpsEmpty(text: tr(context, 'مفيش إجراءات', 'No actions'), icon: Icons.policy_outlined)
              else
                for (final item in shown) _AuditRow(item),
              if (_loading)
                const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow(this.item);
  final Json item;

  @override
  Widget build(BuildContext context) {
    final action = item.str('action');
    final (icon, tone) = switch (action) {
      final a when a.contains('suspend') => (Icons.block, OpsTone.danger),
      final a when a.contains('delete') || a.startsWith('boss_deletion') => (Icons.delete_outline, OpsTone.danger),
      final a when a.contains('password') || a.contains('logout') => (Icons.lock_reset, OpsTone.warning),
      final a when a.contains('override') => (Icons.gavel, OpsTone.info),
      final a when a.contains('broadcast') || a.contains('directive') => (Icons.campaign_outlined, OpsTone.info),
      final a when a.contains('created') || a.contains('reactivated') => (Icons.person_add_alt, OpsTone.success),
      _ => (Icons.history, OpsTone.neutral),
    };
    final at = item.date('createdAt')?.toLocal();
    return OpsCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: toneFill(tone), shape: BoxShape.circle),
          child: Icon(icon, size: 18, color: toneColor(tone)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.str('subject', action), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            if (item.str('details').isNotEmpty)
              Text(item.str('details'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text('${dateOf(at)} · ${timeOf(at)}', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ]),
        ),
      ]),
    );
  }
}
