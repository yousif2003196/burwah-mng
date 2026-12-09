import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// المدير التنفيذي: مراجعة قرارات مديرين الحركة على قرارات مشرفينهم
/// (قبول / رفض نهائي / تحويل / تأكيد)، وإلغاء أي قرار منهم بسبب.
/// قبول مدير الحركة بيتلغي برفض، ورفضه (أو تأكيده لرفض المشرف) بيتلغي بقبول.
class HeadTmDecisionsReviewScreen extends StatefulWidget {
  const HeadTmDecisionsReviewScreen({super.key});

  @override
  State<HeadTmDecisionsReviewScreen> createState() => _HeadTmDecisionsReviewScreenState();
}

class _HeadTmDecisionsReviewScreenState extends State<HeadTmDecisionsReviewScreen> {
  static const _base = 'api/BossOfSupervisor/oversight/tm-decisions';
  OpsApi get _api => sl<OpsApi>();

  // «الكل» افتراضي: التأكيدات كمان قرارات، و«غيّروا» لوحده كان بيبان فاضي لو مدير الحركة أكّد بس.
  String _action = 'all';
  int _days = 30;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJsonList(await _api.get(_base, query: {'action': _action, 'days': _days})));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (list) => setState(() {
        _loading = false;
        _items = list;
      }),
    );
  }

  Future<void> _reverse(Map<String, dynamic> d) async {
    final id = d.integer('id');
    final toAccept = d.str('reverseTo') == 'accept';
    final note = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'إلغاء قرار مدير الحركة', "Reverse the manager's decision"),
        subtitle: '${d.str('kindAr')} «${d.str('title')}»',
        icon: Icons.gavel_rounded,
        iconTone: toAccept ? OpsTone.success : OpsTone.danger,
        children: [
          OpsNote(
            toAccept
                ? tr(sheet, 'العنصر هيتقبل ويتنشر. مدير الحركة والمشرف هيتبلّغوا بالسبب.',
                    'The item will be accepted. The manager and supervisor are told why.')
                : tr(sheet, 'العنصر هيترفض. مدير الحركة والمشرف هيتبلّغوا بالسبب.',
                    'The item will be rejected. The manager and supervisor are told why.'),
            tone: toAccept ? OpsTone.success : OpsTone.danger,
          ),
          OpsField(label: tr(sheet, 'السبب', 'Reason'), controller: note, maxLines: 3, required: true),
        ],
        actions: [
          OpsButton(
            label: toAccept ? tr(sheet, 'ألغيه واقبل', 'Reverse & accept') : tr(sheet, 'ألغيه وارفض', 'Reverse & reject'),
            kind: toAccept ? OpsButtonKind.primary : OpsButtonKind.dangerSolid,
            onPressed: () => Navigator.pop(sheet, true),
          ),
          OpsButton(label: tr(sheet, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
      ),
    );
    final text = note.text.trim();
    if (ok != true || !mounted) return;
    setState(() => _busy.add(id));
    final done = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('$_base/$id/reverse', {'note': text}));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (done) _load();
  }

  OpsTone _tone(String action) => switch (action) {
        'accept' => OpsTone.success,
        'reject' => OpsTone.danger,
        'redirect' => OpsTone.info,
        _ => OpsTone.neutral,
      };

  @override
  Widget build(BuildContext context) {
    void pick(String a) {
      if (a == _action) return;
      setState(() => _action = a);
      _load();
    }

    return OpsPage(
      title: tr(context, 'قرارات مديرين الحركة', "Traffic managers' decisions"),
      subtitle: tr(context, 'قراراتهم على قرارات مشرفينهم · آخر $_days يوم', 'On their supervisors\' decisions · last $_days days'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsChips(chips: [
              OpsChipData(tr(context, 'الكل', 'All'), selected: _action == 'all', onTap: () => pick('all')),
              OpsChipData(tr(context, 'غيّروا قرار المشرف', 'Changed'), selected: _action == 'changed', onTap: () => pick('changed')),
              OpsChipData(tr(context, 'قبول', 'Accepted'), selected: _action == 'accept', onTap: () => pick('accept')),
              OpsChipData(tr(context, 'رفض نهائي', 'Rejected'), selected: _action == 'reject', onTap: () => pick('reject')),
              OpsChipData(tr(context, 'تحويل', 'Redirected'), selected: _action == 'redirect', onTap: () => pick('redirect')),
              OpsChipData(tr(context, 'أكّدوا قرار المشرف', 'Confirmed'), selected: _action == 'confirm', onTap: () => pick('confirm')),
            ]),
            OpsChips(chips: [
              for (final d in const [7, 30, 90])
                OpsChipData(tr(context, 'آخر $d يوم', 'Last $d days'), selected: _days == d, onTap: () {
                  if (_days == d) return;
                  setState(() => _days = d);
                  _load();
                }),
            ]),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(
                text: tr(
                    context,
                    'مفيش قرارات لمديرين الحركة في الفترة دي. الصفحة دي بتعرض بس قرارات مدير الحركة على الإعلانات والطلبات اللي مشرفينه علّقوها أو رفضوها (تأكيد / قبول / رفض / تحويل).',
                    "No traffic-manager decisions in this period. This page only lists a manager's decisions on items their supervisors held or rejected."),
                icon: Icons.fact_check_outlined,
              )
            else
              for (final d in _items) _card(d),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> d) {
    final id = d.integer('id');
    final reversed = d.flag('reversed');
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text('${d.str('kindAr')} · ${d.str('title')}',
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink)),
          ),
          OpsBadge(d.str('actionAr'), tone: _tone(d.str('action'))),
        ]),
        const SizedBox(height: 6),
        Text(
          tr(context,
              'مدير الحركة: ${d.str('managerName')} · ${d.str('governorate')}',
              'Manager: ${d.str('managerName')} · ${d.str('governorate')}'),
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        Text(
          tr(context,
              'قرار المشرف ${d.str('supervisorName')}: ${d.str('originalStatusAr')}'
                  '${d.str('targetName').isNotEmpty ? ' · اتحوّل لـ ${d.str('targetName')}' : ''}',
              'Supervisor ${d.str('supervisorName')}: ${d.str('originalStatus')}'
                  '${d.str('targetName').isNotEmpty ? ' · moved to ${d.str('targetName')}' : ''}'),
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        if (d.str('note').isNotEmpty) ...[
          const SizedBox(height: 6),
          OpsNote(tr(context, 'ملاحظة مدير الحركة: ${d.str('note')}', "Manager's note: ${d.str('note')}"), margin: EdgeInsets.zero),
        ],
        const SizedBox(height: 6),
        Text('${dateOf(d.date('createdAt'))} ${timeOf(d.date('createdAt'))}',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
        if (reversed) ...[
          const SizedBox(height: 8),
          OpsNote(
            tr(context, 'اتلغى بقرارك: ${d.str('reversedNote')}', 'You reversed it: ${d.str('reversedNote')}'),
            tone: OpsTone.warning,
            margin: EdgeInsets.zero,
          ),
        ] else if (d.flag('canReverse')) ...[
          const SizedBox(height: 10),
          OpsButton(
            label: d.str('reverseTo') == 'accept'
                ? tr(context, 'ألغي القرار واقبل', 'Reverse & accept')
                : tr(context, 'ألغي القرار وارفض', 'Reverse & reject'),
            icon: Icons.gavel_rounded,
            kind: d.str('reverseTo') == 'accept' ? OpsButtonKind.tonal : OpsButtonKind.danger,
            busy: _busy.contains(id),
            onPressed: () => _reverse(d),
          ),
        ],
      ]),
    );
  }
}
