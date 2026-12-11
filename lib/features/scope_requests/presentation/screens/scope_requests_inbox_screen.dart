import 'package:flutter/material.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/scope_requests/data/scope_requests_api.dart';
import 'package:barwah_app/features/scope_requests/presentation/screens/scope_expansion_screen.dart' show ScopeRequestCard;

/// The manager's side (traffic manager, or the executive manager for
/// supervisors without one): supervisors asking for more cities. Approve all,
/// some (untick the rest) or reject. A city that already has a supervisor of
/// the same type is unticked with a warning naming him; it can only be given
/// if the manager chooses to put more than one supervisor there.
class ScopeRequestsInboxScreen extends StatefulWidget {
  const ScopeRequestsInboxScreen({super.key, this.focusId});

  final int? focusId;

  @override
  State<ScopeRequestsInboxScreen> createState() => _ScopeRequestsInboxScreenState();
}

class _ScopeRequestsInboxScreenState extends State<ScopeRequestsInboxScreen> {
  final _api = ScopeRequestsApi();
  bool _pending = true;
  List<ScopeJson>? _rows;
  String? _error;
  final Set<int> _busy = {};

  /// Per request: the ticked city keys, and the covered ones the manager
  /// agreed to share.
  final Map<int, Set<int>> _approve = {};
  final Map<int, Set<int>> _shared = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await _api.inbox(pending: _pending);
    if (!mounted) return;
    result.fold(
      (f) => setState(() => _error = f.message),
      (rows) {
        final focus = widget.focusId;
        if (focus != null) {
          final i = rows.indexWhere((r) => r.integer('id') == focus);
          if (i > 0) rows.insert(0, rows.removeAt(i));
        }
        setState(() {
          _rows = rows;
          _error = null;
          _approve.clear();
          _shared.clear();
          for (final r in rows) {
            // Ticked by default: every city nobody of the same type covers yet.
            _approve[r.integer('id')] = {
              for (final c in r.objs('cities'))
                if (c.objs('coveredBy').isEmpty && !c.flag('alreadyCovered')) c.integer('key'),
            };
            _shared[r.integer('id')] = {};
          }
        });
      },
    );
  }

  void _switch(bool pending) {
    if (pending == _pending) return;
    setState(() {
      _pending = pending;
      _rows = null;
    });
    _load();
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _askNote({required String title, required String label, required bool required}) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'رجوع', 'Back'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'تأكيد', 'Confirm'))),
        ],
      ),
    );
    // The dialog is still animating out with the field attached: no dispose here.
    if (ok != true) return null;
    final text = controller.text.trim();
    if (required && text.isEmpty) {
      if (mounted) _notice(tr(context, 'اكتب السبب', 'Write the reason'));
      return null;
    }
    return text;
  }

  Future<void> _decide(ScopeJson r, {required bool reject}) async {
    final id = r.integer('id');
    final approve = reject ? <int>[] : (_approve[id] ?? {}).toList();
    if (!reject && approve.isEmpty) {
      _notice(tr(context, 'اختار مدينة واحدة على الأقل، أو ارفض الطلب', 'Tick a city, or reject'));
      return;
    }
    final total = r.objs('cities').length;
    final note = await _askNote(
      title: reject
          ? tr(context, 'رفض الطلب', 'Reject request')
          : approve.length == total
              ? tr(context, 'الموافقة على كل المدن', 'Approve all cities')
              : tr(context, 'الموافقة على ${approve.length} من $total مدن', 'Approve ${approve.length} of $total cities'),
      label: reject
          ? tr(context, 'سبب الرفض (هيوصل للمشرف)', 'Reason (sent to the supervisor)')
          : tr(context, 'ملاحظة للمشرف (اختياري)', 'Note (optional)'),
      required: reject,
    );
    if (note == null || !mounted) return;
    await _send(r, approve, (_shared[id] ?? {}).where(approve.contains).toList(), note);
  }

  Future<void> _send(ScopeJson r, List<int> approve, List<int> shared, String note) async {
    final id = r.integer('id');
    setState(() => _busy.add(id));
    final result = await _api.decide(id, approveKeys: approve, sharedKeys: shared, note: note.isEmpty ? null : note);
    if (!mounted) return;
    setState(() => _busy.remove(id));
    await result.fold(
      (f) async {
        // Someone of the same type took one of these cities since the list loaded.
        if (f is SharedCityFailure) {
          final share = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              icon: Icon(Icons.warning_amber_rounded, color: AppColors.warningDark),
              title: Text(tr(context, 'خد بالك', 'Heads up')),
              content: Text(f.message),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'رجوع', 'Back'))),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(tr(context, 'أيوه، أكتر من مشرف', 'Yes, share them')),
                ),
              ],
            ),
          );
          if (share == true && mounted) await _send(r, approve, approve, note);
          if (share != true && mounted) _load();
          return;
        }
        _notice(f.message);
      },
      (res) async {
        _notice(res.message.isEmpty ? tr(context, 'تم', 'Done') : res.message);
        await _load();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return OpsPage(
      title: tr(context, 'طلبات توسيع النطاق', 'Area expansion requests'),
      subtitle: tr(context, 'مشرفين طالبين مدن زيادة', 'Supervisors asking for more cities'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: OpsSegmented(
            labels: [tr(context, 'مستنية قرار', 'Waiting'), tr(context, 'اتاخد فيها قرار', 'Decided')],
            index: _pending ? 0 : 1,
            onChanged: (i) => _switch(i == 0),
          ),
        ),
        Expanded(
          child: BrandRefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 100),
              children: [
                if (_error != null && rows == null)
                  OpsErrorView(message: _error!, onRetry: _load)
                else if (rows == null)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                else if (rows.isEmpty)
                  OpsEmpty(
                    text: _pending
                        ? tr(context, 'مفيش طلبات توسيع نطاق مستنية قرار.', 'No requests waiting.')
                        : tr(context, 'مفيش طلبات اتاخد فيها قرار لسه.', 'Nothing decided yet.'),
                    icon: Icons.map_outlined,
                  )
                else
                  for (final r in rows)
                    _pending ? _pendingCard(context, r) : ScopeRequestCard(request: r, header: _supervisorLine(context, r)),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _supervisorLine(BuildContext context, ScopeJson r) {
    final s = r.obj('supervisor');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        OpsAvatar(name: s.str('name'), image: s.strOrNull('image'), size: 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.str('name'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            Text(r.str('typeAr'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (s.str('areasText').isNotEmpty)
              Text('${tr(context, 'نطاقه دلوقتي', 'Covers now')}: ${s.str('areasText')}',
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }

  Widget _pendingCard(BuildContext context, ScopeJson r) {
    final ar = isArabic(context);
    final id = r.integer('id');
    final approve = _approve[id] ?? <int>{};
    final shared = _shared[id] ?? <int>{};
    final busy = _busy.contains(id);
    final cities = r.objs('cities');
    return OpsCard(
      borderColor: id == widget.focusId ? AppColors.primaryDark : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _supervisorLine(context, r),
        if (r.str('reason').isNotEmpty)
          OpsNote('${tr(context, 'السبب', 'Reason')}: ${r.str('reason')}'),
        Text(tr(context, 'المدن المطلوبة (علّم اللي هتوافق عليه)', 'Requested cities (tick the ones you approve)'),
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        for (final c in cities) _cityRow(context, ar, id, c, approve, shared),
        const SizedBox(height: 10),
        if (busy)
          const Center(child: Padding(padding: EdgeInsets.all(6), child: CircularProgressIndicator(strokeWidth: 2)))
        else
          OpsButtonRow(children: [
            OpsButton(
              label: approve.length == cities.length
                  ? tr(context, 'موافقة', 'Approve')
                  : tr(context, 'موافقة على ${approve.length}', 'Approve ${approve.length}'),
              icon: Icons.check_rounded,
              onPressed: approve.isEmpty ? null : () => _decide(r, reject: false),
            ),
            OpsButton(
              label: tr(context, 'رفض', 'Reject'),
              kind: OpsButtonKind.danger,
              icon: Icons.close_rounded,
              onPressed: () => _decide(r, reject: true),
            ),
          ]),
      ]),
    );
  }

  Widget _cityRow(BuildContext context, bool ar, int id, ScopeJson c, Set<int> approve, Set<int> shared) {
    final key = c.integer('key');
    final coveredBy = c.objs('coveredBy');
    final covered = coveredBy.isNotEmpty;
    final already = c.flag('alreadyCovered');
    final sharing = shared.contains(key);
    final name = '${ar ? c.str('name') : c.str('nameEn', c.str('name'))} · '
        '${ar ? c.str('governorate') : c.str('governorateEn', c.str('governorate'))}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        controlAffinity: ListTileControlAffinity.leading,
        value: approve.contains(key),
        onChanged: already || (covered && !sharing)
            ? null
            : (on) => setState(() => on == true ? approve.add(key) : approve.remove(key)),
        title: Text(name, style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600)),
        subtitle: already
            ? Text(tr(context, 'بقت في نطاقه خلاص', 'Already his'), style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary))
            : null,
      ),
      if (covered && !already)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              tr(
                context,
                'خد بالك: المشرف ${coveredBy.map((h) => h.str('name')).join(' و')} بيغطي المدينة دي، فمينفعش ياخدها إلا لو عايز تحط فيها أكتر من مشرف.',
                'Heads up: ${coveredBy.map((h) => h.str('name')).join(' & ')} already covers this city. It can only be given if you want more than one supervisor there.',
              ),
              style: TextStyle(fontSize: 12, color: AppColors.warningDark, height: 1.5),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: sharing,
              onChanged: (on) => setState(() {
                if (on) {
                  shared.add(key);
                  approve.add(key);
                } else {
                  shared.remove(key);
                  approve.remove(key);
                }
              }),
              title: Text(tr(context, 'أحط فيها أكتر من مشرف', 'Put more than one supervisor here'),
                  style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
              subtitle: Text(_shareRule(context, _request(id)),
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ),
          ]),
        ),
    ]);
  }

  ScopeJson _request(int id) => _rows?.firstWhere((x) => x.integer('id') == id, orElse: () => const {}) ?? const {};

  /// How two supervisors of this type share a city.
  static String _shareRule(BuildContext context, ScopeJson request) => switch (request.str('type')) {
        'merchants' => tr(context, 'كل مشرف هيتابع التجار بتوعه بس.', 'Each one follows only his own merchants.'),
        'couriers' => tr(context, 'كل مشرف هيتابع المناديب بتوعه بس، والمناديب الحاليين يفضلوا مع المشرف القديم.',
            'Each one follows only his own couriers; current couriers stay with the old one.'),
        'services' => tr(context, 'الطلبات هتظهر للاتنين ويقدروا يعملوا نفس الإجراءات.', 'Both see the requests and can act on them.'),
        _ => tr(context, 'الاتنين هيشوفوا كل حاجة في المدينة زي بعض.', 'Both see everything in the city.'),
      };
}
