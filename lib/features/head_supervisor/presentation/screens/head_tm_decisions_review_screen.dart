import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// المدير التنفيذي: كل قرارات مديرين الحركة (على قرارات المشرفين، والتصعيدات،
/// والطلبات، والنزاعات، والمناديب، والفريق)، بالمدير والفترة والبحث.
/// القرارات على قرارات المشرفين (قبول / رفض نهائي / تحويل / تأكيد) بيقدر يلغيها بسبب.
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
  String _group = 'all';
  int? _managerId;
  String _search = '';
  int _page = 1;
  bool _loadingMore = false;
  Timer? _searchDebounce;
  Map<String, dynamic> _data = const {};

  /// بيتزوّد مع كل تغيير فلتر: أي رد قديم بيتجاهل.
  int _request = 0;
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

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetch(int page) async => asJson(await _api.get(_base, query: {
        'group': _group,
        'action': _action,
        'managerId': _managerId,
        'days': _days,
        'search': _search,
        'page': page,
      }));

  void _set(VoidCallback change) {
    setState(change);
    _load();
  }

  void _onSearch(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () {
      final term = value.trim();
      if (mounted && term != _search) _set(() => _search = term);
    });
  }

  Future<void> _more() async {
    if (_loadingMore) return;
    final request = _request;
    setState(() => _loadingMore = true);
    final r = await OpsApi.guard(() => _fetch(_page + 1));
    if (!mounted) return;
    setState(() => _loadingMore = false);
    if (request != _request) return;
    r.fold(
      (f) => ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger)),
      (data) => setState(() {
        _page++;
        _data = data;
        _items = [..._items, ...data.objs('items')];
      }),
    );
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() => _fetch(1));
    if (!mounted || request != _request) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (data) => setState(() {
        _loading = false;
        _page = 1;
        _data = data;
        _items = data.objs('items');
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
      if (a != _action) _set(() => _action = a);
    }

    void pickGroup(String g) {
      if (g == _group) return;
      _set(() {
        _group = g;
        _action = 'all';
      });
    }

    final groups = _data.objs('groups');
    final managers = _data.objs('managers');

    return OpsPage(
      title: tr(context, 'قرارات مديرين الحركة', "Traffic managers' decisions"),
      subtitle: tr(context, 'كل قراراتهم وتصرفاتهم · آخر $_days يوم', 'All their decisions and actions · last $_days days'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsSearchField(hint: tr(context, 'بحث في القرارات أو اسم المدير', 'Search decisions or manager name'), onChanged: _onSearch),
            if (managers.isNotEmpty)
              OpsChips(chips: [
                OpsChipData(tr(context, 'كل مديرين الحركة', 'All managers'), selected: _managerId == null, onTap: () {
                  if (_managerId != null) _set(() => _managerId = null);
                }),
                for (final m in managers)
                  OpsChipData(m.str('name'),
                      selected: _managerId == m.integer('id'), onTap: () => _set(() => _managerId = m.integer('id'))),
              ]),
            if (groups.isNotEmpty)
              OpsChips(chips: [
                OpsChipData(tr(context, 'كل القرارات', 'All decisions'), selected: _group == 'all', onTap: () => pickGroup('all')),
                for (final g in groups)
                  OpsChipData(g.str('label'),
                      count: g.integer('count'), selected: _group == g.str('key'), onTap: () => pickGroup(g.str('key'))),
              ]),
            // فلتر نوع القرار لقرارات المشرفين بس.
            if (_group == 'items')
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
                OpsChipData(tr(context, 'آخر $d ${d <= 10 ? 'أيام' : 'يوم'}', 'Last $d days'), selected: _days == d, onTap: () {
                  if (_days != d) _set(() => _days = d);
                }),
            ]),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(
                text: tr(context, 'مفيش قرارات لمديرين الحركة بالاختيارات دي', 'No traffic-manager decisions match'),
                icon: Icons.fact_check_outlined,
              )
            else ...[
              if (_data.flag('truncated'))
                OpsNote(tr(context, 'فيه قرارات أكتر من اللي ظاهر، قلّل المدة أو اختار مدير.', 'More decisions than shown: shorten the period or pick a manager.'),
                    tone: OpsTone.warning),
              for (final d in _items) _card(d),
              if (_data.flag('hasMore'))
                OpsButton(
                    label: tr(context, 'عرض أكتر', 'Show more'), kind: OpsButtonKind.outline, busy: _loadingMore, onPressed: _more),
            ],
          ],
        ),
      ),
    );
  }

  OpsTone _outcomeTone(Map<String, dynamic> d) => switch (d.str('outcome')) {
        'approved' => OpsTone.success,
        'rejected' || 'deleted' => OpsTone.danger,
        'held' => OpsTone.warning,
        _ => _tone(d.str('action')),
      };

  Widget _card(Map<String, dynamic> d) {
    final id = d.integer('id');
    // غير قرارات المشرفين (تصعيد، طلب، نزاع، مندوب، فريق): عرض بس.
    final onSupervisor = d.str('group') == 'items' && id > 0;
    final reversed = d.flag('reversed');
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text('${d.str('kindAr')} · ${d.str('title')}',
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink)),
          ),
          OpsBadge(d.str('actionAr'), tone: _outcomeTone(d)),
        ]),
        const SizedBox(height: 6),
        Text(
          tr(context,
              'مدير الحركة: ${d.str('managerName')}${d.str('governorate').isEmpty ? '' : ' · ${d.str('governorate')}'}',
              'Manager: ${d.str('managerName')}${d.str('governorate').isEmpty ? '' : ' · ${d.str('governorate')}'}'),
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        if (onSupervisor)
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
          OpsNote(
              onSupervisor
                  ? tr(context, 'ملاحظة مدير الحركة: ${d.str('note')}', "Manager's note: ${d.str('note')}")
                  : d.str('note'),
              margin: EdgeInsets.zero),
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
