import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_escalation_sheet.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_server_escalation_card.dart';

/// The merchants supervisor's escalations to the executive manager (from the
/// server): a new escalation about a merchant or an issue, and tracking the
/// head's decision on each.
class MerchantServerEscalationsScreen extends StatefulWidget {
  const MerchantServerEscalationsScreen({super.key, this.focusId});

  /// The escalation a notification pointed at: it comes first and is outlined.
  final int? focusId;

  @override
  State<MerchantServerEscalationsScreen> createState() => _MerchantServerEscalationsScreenState();
}

enum _Filter { all, pending, returned, decided }

class _MerchantServerEscalationsScreenState extends State<MerchantServerEscalationsScreen> {
  List<SupervisorEscalationRecord> _rows = const [];
  bool _loading = true;
  String? _error;
  _Filter _filter = _Filter.all;

  SupervisorEscalationsApi get _api => sl<SupervisorEscalationsApi>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _api.mine();
      if (!mounted) return;
      setState(() {
        _rows = focusFirst(rows, widget.focusId, (r) => r.id);
        _loading = false;
        _error = null;
      });
    } on SupervisorEscalationRejection catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل التصعيدات. اسحب للتحديث.';
      });
    }
  }

  bool _match(SupervisorEscalationRecord r) => _matches(r, _filter);

  static bool _matches(SupervisorEscalationRecord r, _Filter filter) => switch (filter) {
        _Filter.all => true,
        _Filter.pending => r.pending,
        _Filter.returned => r.status == 2,
        _Filter.decided => r.status == 1 || r.status == 3,
      };

  Future<void> _create() => _openSheet(() => MerchantEscalationSheet.show(context));

  /// The supervisor's reply to a returned escalation: a new escalation on the
  /// same reference with their reply and the head's directive.
  Future<void> _followUp(SupervisorEscalationRecord record) =>
      _openSheet(() => MerchantEscalationSheet.show(context, followUpOf: record));

  Future<void> _openSheet(Future<bool?> Function() open) async {
    final created = await open();
    if (created == true && mounted) {
      setState(() => _loading = true);
      await _load();
    }
  }

  /// Latest escalation per reference: replies go to the latest only; older ones
  /// were already answered.
  Map<String, int> get _latestIdByRef {
    final latest = <String, int>{};
    for (final r in _rows) {
      final current = latest[r.refKey];
      if (current == null || r.id > current) latest[r.refKey] = r.id;
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    final visible = _rows.where(_match).toList();
    final latestByRef = _latestIdByRef;
    int count(_Filter f) => _rows.where((r) => _matches(r, f)).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          centerTitle: true,
          title: const Text('تصعيداتي للمدير التنفيذي', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _create,
          icon: const Icon(Icons.campaign_outlined),
          label: const Text('تصعيد جديد'),
        ),
        body: Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                children: [
                  for (final f in _Filter.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text('${switch (f) {
                          _Filter.all => 'الكل',
                          _Filter.pending => 'عند الرئيس',
                          _Filter.returned => 'رجعتلي',
                          _Filter.decided => 'اتحسمت',
                        }} (${count(f)})'),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: BrandRefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                  children: [
                    if (_loading)
                      const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                    else if (_error != null)
                      Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))
                    else if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 60),
                        child: Column(children: [
                          Icon(Icons.inbox_outlined, size: 42, color: AppColors.textMuted),
                          const SizedBox(height: 8),
                          Text(_rows.isEmpty ? 'لسه مصعّدتش حاجة للمدير التنفيذي' : 'مفيش تصعيدات هنا',
                              style: TextStyle(color: AppColors.textSecondary)),
                        ]),
                      )
                    else
                      for (final r in visible) ...[
                        ScrollFx(
                          child: NoticeFocusOutline(
                            radius: 16,
                            focused: widget.focusId != null && r.id == widget.focusId,
                            child: MerchantServerEscalationCard(
                            record: r,
                            onFollowUp: r.returned && latestByRef[r.refKey] == r.id
                                ? () => _followUp(r)
                                : null,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
