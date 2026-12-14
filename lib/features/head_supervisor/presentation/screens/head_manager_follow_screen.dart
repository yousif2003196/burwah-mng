import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_roster_store.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_supervisor_details_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_traffic_manager_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart' show callPhone;

/// المدير التنفيذي: متابعة مدير حركة واحد أول بأول (عرض بس). نشاطه هو ومشرفينه
/// بالوقت، وتصعيداته المفتوحة، ومشرفينه وحالتهم. بتتحدث لوحدها كل 30 ثانية.
/// الإجراءات عليه من «ملف المدير» ([HeadTrafficManagerScreen]).
class HeadManagerFollowScreen extends StatefulWidget {
  const HeadManagerFollowScreen({super.key, required this.managerId, required this.name});

  final int managerId;
  final String name;

  @override
  State<HeadManagerFollowScreen> createState() => _HeadManagerFollowScreenState();
}

class _HeadManagerFollowScreenState extends State<HeadManagerFollowScreen> {
  OpsApi get _api => sl<OpsApi>();
  String get _base => 'api/BossOfSupervisor/traffic-managers/${widget.managerId}';

  /// 0 النشاط، 1 التصعيدات، 2 المشرفين.
  int _tab = 0;
  int _days = 7;
  String _who = 'all';
  int? _supervisorId;
  String _outcome = 'all';
  int _page = 1;

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  Map<String, dynamic> _data = const {};
  Map<String, dynamic> _feed = const {};
  List<Map<String, dynamic>> _items = const [];
  Timer? _timer;

  /// بيتزوّد مع كل تغيير فلتر: أي رد قديم بيتجاهل.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (ModalRoute.of(context)?.isCurrent ?? true) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetchFeed(int page) async => asJson(await _api.get('$_base/activity', query: {
        'who': _who,
        'supervisorId': _supervisorId,
        'outcome': _outcome,
        'days': _days,
        'page': page,
      }));

  Future<void> _load({bool silent = false}) async {
    // فاتح صفحات أقدم: التحديث التلقائي بيحدّث الأرقام بس عشان القايمة متتنطش.
    final keepFeed = silent && _page > 1;
    final request = silent ? _request : ++_request;
    if (!silent) {
      setState(() {
        _loading = _data.isEmpty;
        _error = null;
      });
    }
    final r = await OpsApi.guard(() async => (
          follow: asJson(await _api.get('$_base/follow', query: {'days': _days})),
          feed: keepFeed ? null : await _fetchFeed(1),
        ));
    if (!mounted || request != _request) return;
    r.fold(
      (f) {
        if (silent) return;
        setState(() {
          _loading = false;
          _error = f.message;
        });
      },
      (v) => setState(() {
        _loading = false;
        _error = null;
        _data = v.follow;
        final feed = v.feed;
        // «عرض أكتر» اتضغط أثناء التحديث: نسيب القايمة زي ما هي.
        if (feed != null && (!silent || _page == 1)) {
          _page = 1;
          _feed = feed;
          _items = feed.objs('items');
        }
      }),
    );
  }

  Future<void> _more() async {
    if (_loadingMore) return;
    final request = _request;
    setState(() => _loadingMore = true);
    final r = await OpsApi.guard(() => _fetchFeed(_page + 1));
    if (!mounted) return;
    setState(() => _loadingMore = false);
    if (request != _request) return;
    r.fold(
      (f) => ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(f.message), backgroundColor: AppColors.danger)),
      (feed) => setState(() {
        _page++;
        _feed = feed;
        // صف ممكن يتكرر لو حصل نشاط جديد بين الصفحتين.
        final seen = {for (final i in _items) i.str('id')};
        _items = [..._items, ...feed.objs('items').where((i) => !seen.contains(i.str('id')))];
      }),
    );
  }

  void _set(VoidCallback change) {
    setState(change);
    _load();
  }

  void _pickWho(String who, [int? supervisorId]) => _set(() {
        _who = who;
        _supervisorId = supervisorId;
      });

  /// ملف مدير الحركة: بياناته والإجراءات عليه.
  Future<void> _openFile() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final missing = tr(context, 'مقدرناش نفتح ملف مدير الحركة، حاول تاني.', 'Could not open the manager file, try again.');
    try {
      final all = await HeadSupervisorRosterStore().getAll();
      final manager = all.where((s) => HeadSupervisorApiDataSource.numberFrom(s.id) == widget.managerId).firstOrNull;
      if (!mounted) return;
      if (manager == null) {
        messenger?.showSnackBar(SnackBar(content: Text(missing)));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (pageContext) => HeadTrafficManagerScreen(
          manager: manager,
          onOpenRecord: () => Navigator.of(pageContext).push(MaterialPageRoute<void>(
            builder: (_) => HeadSupervisorSupervisorDetailsScreen(supervisor: manager),
          )),
        ),
      ));
      if (mounted) _load(silent: true);
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(missing)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final manager = _data.obj('manager');
    final escalations = _data.objs('escalations').length;
    final supervisors = _data.objs('supervisors').length;
    return OpsPage(
      title: manager.str('name', widget.name),
      subtitle: tr(context, 'متابعة مدير الحركة · بتتحدث كل 30 ثانية', 'Following the manager · refreshes every 30s'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else ...[
              ..._header(manager),
              OpsChips(chips: [
                for (final d in const [1, 7, 30])
                  OpsChipData(d == 1 ? tr(context, 'النهارده', 'Today') : tr(context, 'آخر $d ${d <= 10 ? 'أيام' : 'يوم'}', 'Last $d days'),
                      selected: _days == d, onTap: () => _set(() => _days = d)),
              ]),
              OpsSegmented(
                labels: [
                  tr(context, 'النشاط', 'Activity'),
                  tr(context, 'تصعيدات ($escalations)', 'Escalations ($escalations)'),
                  tr(context, 'المشرفين ($supervisors)', 'Supervisors ($supervisors)'),
                ],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 12),
              ...switch (_tab) {
                1 => _escalations(),
                2 => _supervisors(),
                _ => _activity(),
              },
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _header(Map<String, dynamic> m) {
    final s = _data.obj('stats');
    final online = m.flag('isOnline');
    final last = m.date('lastSeenAt') ?? m.date('lastActivityAt');
    final oldest = s.intOrNull('oldestEscalationHours');
    final avg = s.dblOrNull('avgDecisionHours');
    final phone = m.str('phone');
    return [
      OpsCard(
        borderColor: m.flag('isFrozen') ? AppColors.dangerBorder : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            OpsAvatar(name: m.str('name'), image: m.strOrNull('image'), size: 52, dot: online ? AppColors.success : AppColors.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.str('name'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text([m.str('kindAr'), m.str('areas')].where((t) => t.isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text(
                  online
                      ? tr(context, 'متصل دلوقتي', 'Online now')
                      : last == null
                          ? tr(context, 'مفيش نشاط مسجّل', 'No recorded activity')
                          : tr(context, 'آخر ظهور ${ago(context, last)}', 'Last seen ${ago(context, last)}'),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: online ? AppColors.success : AppColors.textMuted),
                ),
              ]),
            ),
            if (phone.isNotEmpty)
              IconButton(
                tooltip: tr(context, 'اتصال', 'Call'),
                icon: Icon(Icons.call_outlined, color: AppColors.primaryDark),
                onPressed: () => callPhone(context, phone),
              ),
          ]),
          if (m.flag('isFrozen')) ...[
            const SizedBox(height: 8),
            OpsNote(tr(context, 'الحساب متعلّق: شغله وتصعيداته بتيجي عندك.', 'Suspended: their work comes to you.'),
                tone: OpsTone.danger, margin: EdgeInsets.zero),
          ],
          const SizedBox(height: 10),
          OpsButton(
            label: tr(context, 'ملف المدير والإجراءات', 'Manager file & actions'),
            icon: Icons.manage_accounts_outlined,
            kind: OpsButtonKind.outline,
            onPressed: _openFile,
          ),
        ]),
      ),
      OpsStatsRow(tiles: [
        OpsStatTile(value: '${s.integer('ownActions')}', label: tr(context, 'قراراته هو', 'Own decisions'), highlighted: true),
        OpsStatTile(value: '${s.integer('teamActions')}', label: tr(context, 'قرارات مشرفينه', "Team's decisions")),
        OpsStatTile(
          value: '${s.integer('openEscalations')}',
          label: tr(context, 'تصعيدات مستنياه', 'Open escalations'),
          color: s.integer('openEscalations') > 0 ? AppColors.danger : null,
          onTap: () => setState(() => _tab = 1),
        ),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        OpsBadge(tr(context, 'حسم ${s.integer('resolved')}', 'Resolved ${s.integer('resolved')}'), tone: OpsTone.success),
        OpsBadge(tr(context, 'رجّع ${s.integer('returned')}', 'Returned ${s.integer('returned')}')),
        OpsBadge(tr(context, 'رفعلك ${s.integer('forwarded')}', 'Sent to you ${s.integer('forwarded')}'), tone: OpsTone.warning),
        if (avg != null)
          OpsBadge(tr(context, 'متوسط الرد ${avg.toStringAsFixed(1)} ساعة', 'Avg reply ${avg.toStringAsFixed(1)}h'),
              icon: Icons.timer_outlined),
        if (oldest != null && oldest > 0)
          OpsBadge(tr(context, 'أقدم تصعيد من $oldest ساعة', 'Oldest waiting ${oldest}h'), tone: OpsTone.danger, icon: Icons.schedule),
      ]),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _activity() {
    final picked = _data.objs('supervisors').where((s) => s.integer('id') == _supervisorId).firstOrNull;
    return [
      OpsChips(chips: [
        if (picked != null) OpsChipData('${picked.str('name')} ✕', selected: true, onTap: () => _pickWho('all')),
        OpsChipData(tr(context, 'الكل', 'All'), selected: _who == 'all', onTap: () => _pickWho('all')),
        OpsChipData(tr(context, 'هو بس', 'Manager only'), selected: _who == 'manager', onTap: () => _pickWho('manager')),
        OpsChipData(tr(context, 'مشرفينه', 'Team'), selected: _who == 'team' && picked == null, onTap: () => _pickWho('team')),
      ]),
      OpsChips(chips: [
        for (final (key, ar, en) in const [
          ('all', 'كل النتايج', 'Any result'),
          ('approved', 'قبول', 'Approved'),
          ('rejected', 'رفض', 'Rejected'),
          ('held', 'تعليق', 'Held'),
          ('deleted', 'حذف', 'Deleted'),
          ('other', 'غيره', 'Other'),
        ])
          OpsChipData(tr(context, ar, en), selected: _outcome == key, onTap: () => _set(() => _outcome = key)),
      ]),
      if (_feed.flag('truncated'))
        OpsNote(tr(context, 'فيه نشاط أكتر من اللي ظاهر في الفترة دي، قلّل المدة.', 'More activity than shown, shorten the period.'),
            tone: OpsTone.warning),
      if (_items.isEmpty)
        OpsEmpty(text: tr(context, 'مفيش نشاط في الفترة دي', 'No activity in this period'), icon: Icons.history)
      else
        for (final i in _items) _activityCard(i),
      if (_feed.flag('hasMore'))
        OpsButton(label: tr(context, 'عرض أكتر', 'Show more'), kind: OpsButtonKind.outline, busy: _loadingMore, onPressed: _more),
    ];
  }

  Widget _activityCard(Map<String, dynamic> i) {
    final byManager = i.str('by') == 'manager';
    final tone = switch (i.str('outcome')) {
      'approved' => OpsTone.success,
      'rejected' || 'deleted' => OpsTone.danger,
      'held' => OpsTone.warning,
      _ => OpsTone.neutral,
    };
    return OpsCard(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(
              byManager
                  ? tr(context, 'مدير الحركة · ${i.str('groupAr')}', 'Manager · ${i.str('groupAr')}')
                  : '${i.str('supervisorName')} · ${i.str('supervisorTypeAr')}',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: byManager ? AppColors.primaryDark : AppColors.textSecondary),
            ),
          ),
          Text(ago(context, i.date('createdAt')), style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ]),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(i.str('subject'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
          ),
          const SizedBox(width: 8),
          OpsBadge(i.str('actionAr'), tone: tone),
        ]),
        if (i.str('details').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(i.str('details'),
              maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }

  List<Widget> _escalations() {
    final list = _data.objs('escalations');
    if (list.isEmpty) return [OpsEmpty(text: tr(context, 'مفيش تصعيدات مستنياه 👌', 'Nothing waiting'), icon: Icons.task_alt_rounded)];
    return [
      for (final e in list)
        OpsCard(
          borderColor: e.integer('hours') >= 24 ? AppColors.dangerBorder : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(e.str('title'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink)),
              ),
              OpsBadge(ago(context, e.date('createdAt')),
                  icon: Icons.schedule, tone: e.integer('hours') >= 24 ? OpsTone.danger : OpsTone.neutral),
            ]),
            const SizedBox(height: 4),
            Text([e.str('departmentAr'), e.str('supervisorName'), e.str('refKey')].where((t) => t.isNotEmpty).join(' · '),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (e.str('reason').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(e.str('reason'), style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
            ],
          ]),
        ),
    ];
  }

  List<Widget> _supervisors() {
    final list = _data.objs('supervisors');
    if (list.isEmpty) return [OpsEmpty(text: tr(context, 'مفيش مشرفين تحته', 'No supervisors'), icon: Icons.group_off_outlined)];
    return [for (final s in list) _supervisorCard(s)];
  }

  /// الضغط على المشرف بيعرض نشاطه هو بس.
  Widget _supervisorCard(Map<String, dynamic> s) {
    final online = s.flag('isOnline');
    final last = s.date('lastSeenAt') ?? s.date('lastActivityAt');
    return OpsCard(
      onTap: () {
        _tab = 0;
        _pickWho('team', s.integer('id'));
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          OpsAvatar(name: s.str('name'), size: 38, dot: online ? AppColors.success : AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.str('name'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text([s.str('typeAr'), s.str('areas')].where((t) => t.isNotEmpty).join(' · '),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            ]),
          ),
          if (s.flag('isFrozen'))
            OpsBadge(tr(context, 'معلّق', 'Suspended'), tone: OpsTone.danger)
          else if (!s.flag('isDistributed', true))
            OpsBadge(tr(context, 'غير موزّع', 'Undistributed'), tone: OpsTone.warning),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(tr(context, '${s.integer('actions')} إجراء', '${s.integer('actions')} actions'), tone: OpsTone.info),
          OpsBadge(tr(context, 'النهارده ${s.integer('today')}', 'Today ${s.integer('today')}')),
          if (s.integer('rejected') > 0)
            OpsBadge(tr(context, 'رفض ${s.integer('rejected')}', 'Rejected ${s.integer('rejected')}'), tone: OpsTone.danger),
          if (s.integer('openEscalations') > 0)
            OpsBadge(tr(context, 'تصعيدات مفتوحة ${s.integer('openEscalations')}', 'Open escalations ${s.integer('openEscalations')}'),
                tone: OpsTone.warning),
          if (!online && last != null) OpsBadge(tr(context, 'آخر ظهور ${ago(context, last)}', 'Last seen ${ago(context, last)}')),
        ]),
      ]),
    );
  }
}
