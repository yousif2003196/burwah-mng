import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/core/widgets/supervisor_scope_card.dart';
import 'package:barwah_app/features/scope_requests/data/scope_requests_api.dart';

/// The supervisor's side: his area now, his requests to cover more cities
/// (in his governorate or another one) and their status, and a new request.
class ScopeExpansionScreen extends StatefulWidget {
  const ScopeExpansionScreen({super.key, this.focusId});

  /// The request a notification points at.
  final int? focusId;

  @override
  State<ScopeExpansionScreen> createState() => _ScopeExpansionScreenState();
}

class _ScopeExpansionScreenState extends State<ScopeExpansionScreen> {
  final _api = ScopeRequestsApi();
  List<ScopeJson>? _rows;
  String? _error;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    SupervisorScope.ensureLoaded(force: true);
    _load();
  }

  Future<void> _load() async {
    final result = await _api.mine();
    if (!mounted) return;
    result.fold(
      (f) => setState(() => _error = f.message),
      (rows) => setState(() {
        _rows = rows;
        _error = null;
      }),
    );
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _new() async {
    final sent = await pushPage<bool>(context, const ScopeRequestFormScreen());
    if (sent == true && mounted) _load();
  }

  Future<void> _cancel(ScopeJson r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'إلغاء الطلب', 'Cancel request')),
        content: Text(tr(context, 'متأكد إنك عايز تلغي الطلب ده؟', 'Cancel this request?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'لأ', 'No'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'إلغاء الطلب', 'Cancel it'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final id = r.integer('id');
    setState(() => _busy.add(id));
    final result = await _api.cancel(id);
    if (!mounted) return;
    setState(() => _busy.remove(id));
    result.fold((f) => _notice(f.message), (res) {
      _notice(res.message.isEmpty ? tr(context, 'اتلغى الطلب', 'Cancelled') : res.message);
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return OpsPage(
      title: tr(context, 'توسيع نطاقي', 'Expand my area'),
      subtitle: tr(context, 'اطلب مدن زيادة من مدير الحركة', 'Ask for more cities'),
      body: BrandRefreshIndicator(
        onRefresh: () async {
          await SupervisorScope.ensureLoaded(force: true);
          await _load();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 100),
          children: [
            const SupervisorScopeCard(showExpand: false),
            OpsButton(
              label: tr(context, 'طلب توسيع النطاق', 'Request more cities'),
              icon: Icons.add_location_alt_outlined,
              onPressed: _new,
            ),
            const SizedBox(height: 16),
            OpsSectionTitle(tr(context, 'طلباتي', 'My requests')),
            if (_error != null && rows == null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (rows == null)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (rows.isEmpty)
              OpsEmpty(text: tr(context, 'مبعتش طلبات لسه.', 'No requests yet.'), icon: Icons.map_outlined)
            else
              for (final r in rows)
                ScopeRequestCard(
                  request: r,
                  highlighted: r.integer('id') == widget.focusId,
                  footer: r.str('status') == 'pending'
                      ? Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: _busy.contains(r.integer('id'))
                              ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                              : TextButton.icon(
                                  onPressed: () => _cancel(r),
                                  icon: Icon(Icons.close_rounded, size: 18, color: AppColors.danger),
                                  label: Text(tr(context, 'إلغاء الطلب', 'Cancel'), style: TextStyle(color: AppColors.danger)),
                                ),
                        )
                      : null,
                ),
          ],
        ),
      ),
    );
  }
}

/// One request: status, who decides, the cities (approved ones marked once
/// decided), the reason and the decision note.
class ScopeRequestCard extends StatelessWidget {
  const ScopeRequestCard({super.key, required this.request, this.highlighted = false, this.header, this.footer});

  final ScopeJson request;
  final bool highlighted;
  final Widget? header;
  final Widget? footer;

  static (String, OpsTone) statusOf(BuildContext context, String status) => switch (status) {
        'approved' => (tr(context, 'اتوافق عليه', 'Approved'), OpsTone.success),
        'partial' => (tr(context, 'اتوافق على جزء', 'Partly approved'), OpsTone.success),
        'rejected' => (tr(context, 'مرفوض', 'Rejected'), OpsTone.danger),
        'cancelled' => (tr(context, 'اتلغى', 'Cancelled'), OpsTone.neutral),
        _ => (tr(context, 'مستني قرار', 'Waiting'), OpsTone.warning),
      };

  @override
  Widget build(BuildContext context) {
    final r = request;
    final ar = isArabic(context);
    final status = r.str('status');
    final (label, tone) = statusOf(context, status);
    final decided = status == 'approved' || status == 'partial' || status == 'rejected';
    final byGov = <String, List<ScopeJson>>{};
    for (final c in r.objs('cities')) {
      byGov.putIfAbsent(ar ? c.str('governorate') : c.str('governorateEn', c.str('governorate')), () => []).add(c);
    }
    final who = r.str('managerRole') == 'headOfSupervisors'
        ? tr(context, 'المدير التنفيذي', 'Executive manager')
        : [tr(context, 'مدير الحركة', 'Traffic manager'), r.str('managerName')].where((s) => s.isNotEmpty).join(' ');
    return OpsCard(
      borderColor: highlighted ? AppColors.primaryDark : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (header != null) header!,
        Row(children: [
          OpsBadge(label, tone: tone),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${tr(context, 'عند', 'To')}: $who',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(dateOf(r.date('createdAt')?.toLocal()), style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 10),
        for (final e in byGov.entries) ...[
          Text(e.key, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in e.value)
              _CityChip(
                name: ar ? c.str('name') : c.str('nameEn', c.str('name')),
                state: !decided ? null : c.flag('approved'),
              ),
          ]),
          const SizedBox(height: 8),
        ],
        if (r.str('reason').isNotEmpty)
          Text('${tr(context, 'السبب', 'Reason')}: ${r.str('reason')}', style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
        if (r.str('decisionNote').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OpsNote(
              '${tr(context, 'ملاحظة القرار', 'Decision note')}: ${r.str('decisionNote')}',
              tone: status == 'rejected' ? OpsTone.danger : OpsTone.info,
              margin: EdgeInsets.zero,
            ),
          ),
        if (decided && r.str('decidedBy').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${tr(context, 'القرار', 'Decided by')}: ${r.str('decidedBy')} · ${dateOf(r.date('decidedAt')?.toLocal())}',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ),
        if (footer != null) footer!,
      ]),
    );
  }
}

/// A requested city; [state] true = approved, false = refused, null = waiting.
class _CityChip extends StatelessWidget {
  const _CityChip({required this.name, required this.state});

  final String name;
  final bool? state;

  @override
  Widget build(BuildContext context) {
    final (fill, fg, icon) = switch (state) {
      true => (AppColors.successLight, AppColors.success, Icons.check_rounded),
      false => (AppColors.dangerLight, AppColors.danger, Icons.close_rounded),
      null => (AppColors.infoLight, AppColors.ink, null),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 3)],
        Text(name, style: TextStyle(fontSize: 12, color: fg)),
      ]),
    );
  }
}

/// New request: pick a governorate (his own or another), tick the cities he
/// wants (cities with a supervisor of his type don't show), across as many
/// governorates as he likes, add a reason and send.
class ScopeRequestFormScreen extends StatefulWidget {
  const ScopeRequestFormScreen({super.key});

  @override
  State<ScopeRequestFormScreen> createState() => _ScopeRequestFormScreenState();
}

class _ScopeRequestFormScreenState extends State<ScopeRequestFormScreen> {
  final _api = ScopeRequestsApi();
  final _reason = TextEditingController();

  List<ScopeJson> _governorates = const [];
  int? _gov;
  ScopeJson? _options;
  bool _loading = true;
  String? _error;
  bool _sending = false;

  /// Picked city keys, with their names for the summary.
  final Map<int, String> _picked = {};

  @override
  void initState() {
    super.initState();
    _load(null);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load(int? gov) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _api.options(governorateId: gov);
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (data) {
        setState(() {
          _governorates = data.objs('governorates');
          _options = gov == null ? null : data;
          _gov = gov;
          _loading = false;
        });
        // First open: start on his own governorate.
        if (gov == null) {
          final primary = data.intOrNull('primaryGovernorateId');
          if (primary != null) _load(primary);
        }
      },
    );
  }

  String _govName(BuildContext context, ScopeJson g) => isArabic(context) ? g.str('ar') : g.str('en', g.str('ar'));

  Future<void> _send() async {
    if (_picked.isEmpty) return;
    setState(() => _sending = true);
    final result = await _api.create(_picked.keys.toList(), _reason.text.trim());
    if (!mounted) return;
    setState(() => _sending = false);
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message))),
      (res) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res.message.isEmpty ? tr(context, 'اتبعت الطلب', 'Request sent') : res.message)));
        Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = isArabic(context);
    final options = _options;
    final cities = options?.objs('cities') ?? const <ScopeJson>[];
    final available = cities.where((c) => c.str('status') == 'available').toList();
    final hidden = options?.integer('hiddenCount') ?? 0;
    final govLabel = _governorates.where((g) => g.integer('id') == _gov).map((g) => _govName(context, g)).firstOrNull ?? '';
    final allPicked = available.isNotEmpty && available.every((c) => _picked.containsKey(c.integer('key')));
    return OpsPage(
      title: tr(context, 'طلب توسيع النطاق', 'Request more cities'),
      subtitle: tr(context, 'الطلب هيروح لمدير الحركة بتاعك', 'Goes to your traffic manager'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          OpsNote(tr(context,
              'اختار المحافظة (محافظتك أو أي محافظة تانية) وبعدين المدن اللي عايز تشرف عليها. تقدر تختار مدن من أكتر من محافظة في نفس الطلب.',
              'Pick a governorate (yours or another) then the cities. You can pick cities from several governorates.')),
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsLabel(tr(context, 'المحافظة', 'Governorate'), required: true),
              DropdownButtonFormField<int>(
                key: ValueKey(_gov),
                initialValue: _gov,
                isExpanded: true,
                hint: Text(tr(context, 'اختار محافظة', 'Pick a governorate')),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: [
                  for (final g in _governorates)
                    DropdownMenuItem(
                      value: g.integer('id'),
                      child: Text(
                        g.flag('isPrimary')
                            ? '${_govName(context, g)} (${tr(context, 'محافظتك', 'yours')})'
                            : _govName(context, g),
                      ),
                    ),
                ],
                onChanged: _loading
                    ? null
                    : (id) {
                        if (id != null && id != _gov) _load(id);
                      },
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                OpsErrorView(message: _error!, onRetry: () => _load(_gov))
              else if (options != null) ...[
                OpsSectionTitle(
                  tr(context, 'مدن $govLabel', 'Cities of $govLabel'),
                  trailing: available.isEmpty
                      ? null
                      : TextButton(
                          onPressed: () => setState(() {
                            for (final c in available) {
                              if (allPicked) {
                                _picked.remove(c.integer('key'));
                              } else {
                                _picked[c.integer('key')] = '${c.str('name')} ($govLabel)';
                              }
                            }
                          }),
                          child: Text(allPicked ? tr(context, 'إلغاء الكل', 'Clear all') : tr(context, 'اختيار الكل', 'Select all')),
                        ),
                ),
                if (cities.isEmpty)
                  Text(tr(context, 'مفيش مدن متاحة في المحافظة دي.', 'No cities available here.'),
                      style: TextStyle(color: AppColors.textSecondary))
                else
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in cities)
                      if (c.str('status') == 'available')
                        FilterChip(
                          label: Text(ar ? c.str('name') : c.str('nameEn', c.str('name'))),
                          selected: _picked.containsKey(c.integer('key')),
                          onSelected: (on) => setState(() {
                            if (on) {
                              _picked[c.integer('key')] = '${c.str('name')} ($govLabel)';
                            } else {
                              _picked.remove(c.integer('key'));
                            }
                          }),
                        )
                      else
                        Chip(
                          avatar: Icon(c.str('status') == 'mine' ? Icons.check_circle_outline : Icons.hourglass_top_rounded,
                              size: 16, color: AppColors.textSecondary),
                          label: Text(
                            '${ar ? c.str('name') : c.str('nameEn', c.str('name'))} · '
                            '${c.str('status') == 'mine' ? tr(context, 'في نطاقك', 'yours') : tr(context, 'في طلب', 'requested')}',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                  ]),
                if (hidden > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      tr(context, '$hidden مدينة عليها مشرف من نفس نوعك ومش ظاهرة.',
                          '$hidden cities already have a supervisor of your type and are hidden.'),
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ]),
          ),
          if (_picked.isNotEmpty)
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OpsSectionTitle(tr(context, 'اللي اخترته (${_picked.length})', 'Picked (${_picked.length})')),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final e in _picked.entries)
                    InputChip(
                      label: Text(e.value, style: const TextStyle(fontSize: 12)),
                      onDeleted: () => setState(() => _picked.remove(e.key)),
                    ),
                ]),
              ]),
            ),
          OpsField(
            label: tr(context, 'السبب (اختياري)', 'Reason (optional)'),
            hint: tr(context, 'مثلًا: عندي عميل في المدينة دي', 'e.g. I have a client there'),
            controller: _reason,
            maxLines: 3,
          ),
          OpsButton(
            label: tr(context, 'ابعت الطلب', 'Send request'),
            icon: Icons.send_rounded,
            busy: _sending,
            onPressed: _picked.isEmpty || _sending ? null : _send,
          ),
        ],
      ),
    );
  }
}
