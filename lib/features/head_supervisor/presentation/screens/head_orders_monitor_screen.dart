import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/requests/head_order_details_sheet.dart';

/// المدير التنفيذي: متابعة لحظية للطلبات الشغالة في كل المحافظات (عرض بس).
/// فوق: إجمالي الشغال والمتعطل وسبب التعطيل، وكل محافظة برقمها. تحت: الطلبات
/// المتعطلة (أو كل الشغال، أو كل الطلبات)، بالبحث وفلتر مدير الحركة والفترة،
/// وزرار «نبّه المسئولين» بيبعت للمسئول عن سبب التعطيل ومدير حركته. الضغط على
/// الطلب بيفتح تفاصيله ([HeadOrderDetailsSheet]). بتتحدث لوحدها كل 30 ثانية.
class HeadOrdersMonitorScreen extends StatefulWidget {
  const HeadOrdersMonitorScreen({super.key});

  @override
  State<HeadOrdersMonitorScreen> createState() => _HeadOrdersMonitorScreenState();
}

class _HeadOrdersMonitorScreenState extends State<HeadOrdersMonitorScreen> {
  static const _base = 'api/BossOfSupervisor/oversight/orders';
  OpsApi get _api => sl<OpsApi>();

  static const _filters = ['stuck', 'active', 'all'];

  int? _gov;
  int? _managerId;
  int _days = 3;
  String _filter = 'stuck';
  String _search = '';
  int _page = 1;
  bool _loadingMore = false;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  List<Map<String, dynamic>> _items = const [];
  Timer? _timer;
  Timer? _searchDebounce;
  final Set<int> _busy = {};

  /// بيتزوّد مع كل تغيير فلتر: أي رد قديم بيتجاهل.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      // اللي فاتح صفحات أقدم مش بنرجّعه للأول.
      if (_page == 1 && (ModalRoute.of(context)?.isCurrent ?? true)) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetch(int page) async => asJson(await _api.get(_base, query: {
        'governorateId': _gov,
        'filter': _filter,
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
        final seen = {for (final o in _items) o.integer('id')};
        _items = [..._items, ...data.objs('items').where((o) => !seen.contains(o.integer('id')))];
      }),
    );
  }

  Future<void> _load({bool silent = false}) async {
    final request = silent ? _request : ++_request;
    if (!silent) {
      setState(() {
        _loading = _data.isEmpty;
        _error = null;
      });
    }
    final r = await OpsApi.guard(() => _fetch(1));
    if (!mounted || request != _request || (silent && _page > 1)) return;
    r.fold(
      (f) {
        if (!silent) {
          setState(() {
            _loading = false;
            _error = f.message;
          });
        }
      },
      (data) => setState(() {
        _loading = false;
        _error = null;
        _page = 1;
        _data = data;
        _items = data.objs('items');
      }),
    );
  }

  Future<void> _ping(Map<String, dynamic> o) async {
    final id = o.integer('id');
    final note = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'تنبيه على الطلب #$id', 'Alert on order #$id'),
        subtitle: tr(sheet, 'للمسئول عن سبب التعطيل في ${o.str('governorate')} ومدير الحركة بتاعه',
            'To whoever is in charge of the delay in ${o.str('governorate')} and their traffic manager'),
        icon: Icons.campaign_outlined,
        iconTone: OpsTone.warning,
        children: [
          if (o.str('stuckLabel').isNotEmpty) OpsNote(o.str('stuckLabel'), tone: OpsTone.warning),
          OpsField(label: tr(sheet, 'ملاحظة (اختياري)', 'Note (optional)'), controller: note, maxLines: 2),
        ],
        actions: [
          OpsButton(label: tr(sheet, 'ابعت التنبيه', 'Send'), icon: Icons.send_rounded, onPressed: () => Navigator.pop(sheet, true)),
          OpsButton(label: tr(sheet, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
      ),
    );
    final text = note.text.trim();
    if (ok != true || !mounted) return;
    setState(() => _busy.add(id));
    await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('$_base/$id/ping', {'note': text}));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (mounted) setState(() => _busy.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final totals = _data.obj('totals');
    final govs = _data.objs('governorates');
    final managers = _data.objs('managers');
    final everything = _filter == 'all';
    return OpsPage(
      title: tr(context, 'متابعة الطلبات', 'Orders monitor'),
      subtitle: tr(context, 'الطلبات في كل المحافظات · بتتحدث كل 30 ثانية', 'Orders everywhere · refreshes every 30s'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsSearchField(
              hint: tr(context, 'رقم الطلب، أو اسم/تليفون العميل أو التاجر أو المندوب', 'Order number, or customer / seller / courier'),
              onChanged: _onSearch,
            ),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else ...[
              OpsStatsRow(tiles: [
                OpsStatTile(label: tr(context, 'شغالة', 'Active'), value: '${totals.integer('active')}', highlighted: true),
                OpsStatTile(label: tr(context, 'متعطلة', 'Stuck'), value: '${totals.integer('stuck')}', color: AppColors.danger),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                OpsBadge(tr(context, 'من غير مندوب: ${totals.integer('noCourier')}', 'No courier: ${totals.integer('noCourier')}'),
                    tone: OpsTone.danger, icon: Icons.delivery_dining_outlined),
                OpsBadge(tr(context, 'تاجر متأخر: ${totals.integer('sellerSlow')}', 'Slow seller: ${totals.integer('sellerSlow')}'),
                    tone: OpsTone.warning, icon: Icons.storefront_outlined),
                OpsBadge(tr(context, 'توصيل طويل: ${totals.integer('longDelivery')}', 'Long delivery: ${totals.integer('longDelivery')}'),
                    tone: OpsTone.warning, icon: Icons.timer_outlined),
                OpsBadge(tr(context, 'مستني موافقة: ${totals.integer('approval')}', 'Awaiting approval: ${totals.integer('approval')}'),
                    icon: Icons.hourglass_top_outlined),
              ]),
              const SizedBox(height: 12),
              OpsChips(chips: [
                OpsChipData(tr(context, 'كل المحافظات', 'All governorates'), selected: _gov == null, onTap: () {
                  if (_gov != null) _set(() => _gov = null);
                }),
                for (final g in govs)
                  if (g.intOrNull('governorateId') != null)
                    OpsChipData(
                      '${g.str('governorate')} ${g.integer('stuck') > 0 ? '⚠️${g.integer('stuck')}' : ''}'.trim(),
                      count: g.integer('active'),
                      selected: _gov == g.intOrNull('governorateId'),
                      onTap: () => _set(() => _gov = g.intOrNull('governorateId')),
                    ),
              ]),
              if (managers.isNotEmpty)
                OpsChips(chips: [
                  OpsChipData(tr(context, 'كل مديرين الحركة', 'All managers'), selected: _managerId == null, onTap: () {
                    if (_managerId != null) _set(() => _managerId = null);
                  }),
                  for (final m in managers)
                    OpsChipData(m.str('name'),
                        selected: _managerId == m.integer('id'), onTap: () => _set(() => _managerId = m.integer('id'))),
                ]),
              OpsChips(chips: [
                for (final d in const [3, 7, 30, 90])
                  OpsChipData(tr(context, 'آخر $d ${d <= 10 ? 'أيام' : 'يوم'}', 'Last $d days'), selected: _days == d, onTap: () {
                    if (_days != d) _set(() => _days = d);
                  }),
              ]),
              OpsSegmented(
                labels: [
                  tr(context, 'المتعطلة بس', 'Stuck only'),
                  tr(context, 'كل الشغال', 'All active'),
                  tr(context, 'كل الطلبات', 'All orders'),
                ],
                index: _filters.indexOf(_filter),
                onChanged: (i) {
                  if (_filters[i] != _filter) _set(() => _filter = _filters[i]);
                },
              ),
              const SizedBox(height: 8),
              Text(
                tr(context, '${_data.integer('total')} طلب', '${_data.integer('total')} orders'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 6),
              if (_data.flag('truncated'))
                OpsNote(
                  everything
                      ? tr(context, 'الطلبات كتير: الأرقام والقايمة لأحدث ${_data.integer('limit')} طلب بس. قلّل الفترة أو ابحث برقم الطلب.',
                          'Only the newest ${_data.integer('limit')} orders are counted. Shorten the period or search by number.')
                      : tr(context, 'الطلبات كتير: الأرقام والقايمة لأقدم ${_data.integer('limit')} طلب شغال بس. قلّل الفترة أو ابحث برقم الطلب.',
                          'Only the oldest ${_data.integer('limit')} active orders are counted. Shorten the period or search by number.'),
                  tone: OpsTone.warning,
                ),
              if (_items.isEmpty)
                OpsEmpty(
                  text: _search.isNotEmpty
                      ? tr(context, 'مفيش طلب بالبحث ده في الفترة دي', 'No order matches in this period')
                      : switch (_filter) {
                          'stuck' => tr(context, 'مفيش طلبات متعطلة دلوقتي 👌', 'Nothing stuck right now'),
                          'active' => tr(context, 'مفيش طلبات شغالة', 'No active orders'),
                          _ => tr(context, 'مفيش طلبات في الفترة دي', 'No orders in this period'),
                        },
                  icon: _search.isNotEmpty ? Icons.search_off_rounded : Icons.task_alt_rounded,
                )
              else
                for (final o in _items) _card(o),
              if (_data.flag('hasMore'))
                OpsButton(
                    label: tr(context, 'عرض أكتر', 'Show more'), kind: OpsButtonKind.outline, busy: _loadingMore, onPressed: _more),
            ],
          ],
        ),
      ),
    );
  }

  /// «من ساعتين و10 دقايق · اتعمل 14:05» بدل «من 130 دقيقة».
  /// وقت الطلب بيتحسب من الدقايق اللي السيرفر حسبها (بتوقيت الجهاز)، عشان
  /// تاريخ الطلب الخام من السيرفر من غير منطقة زمنية وكان بيظهر بفرق ساعات.
  String _since(int minutes) {
    final m = minutes < 0 ? 0 : minutes;
    final String ago;
    if (m < 60) {
      ago = tr(context, 'من $m دقيقة', '$m min ago');
    } else if (m < 24 * 60) {
      final h = m ~/ 60, r = m % 60;
      ago = r == 0
          ? tr(context, 'من $h ساعة', '${h}h ago')
          : tr(context, 'من $h ساعة و$r دقيقة', '${h}h ${r}m ago');
    } else {
      final d = m ~/ (24 * 60), h = (m % (24 * 60)) ~/ 60;
      ago = h == 0
          ? tr(context, 'من $d يوم', '${d}d ago')
          : tr(context, 'من $d يوم و$h ساعة', '${d}d ${h}h ago');
    }
    final at = DateTime.now().subtract(Duration(minutes: m));
    final now = DateTime.now();
    final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
    final when = sameDay ? timeOf(at) : '${dateOf(at)} ${timeOf(at)}';
    return '$ago · ${tr(context, 'اتعمل', 'placed')} $when';
  }

  Widget _card(Map<String, dynamic> o) {
    final id = o.integer('id');
    final stuck = o.str('stuck').isNotEmpty;
    final managers = o.strs('managers').join('، ');
    return OpsCard(
      onTap: () => showOpsSheet<void>(context, (_) => HeadOrderDetailsSheet(orderId: id)),
      borderColor: stuck ? AppColors.dangerBorder : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(tr(context, 'طلب #$id · ${money(o.dbl('total'))}', 'Order #$id · ${money(o.dbl('total'))}'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.ink)),
          ),
          OpsBadge(o.str('statusAr')),
        ]),
        const SizedBox(height: 4),
        Text(
          [
            o.str('governorate'),
            if (o.str('merchant').isNotEmpty) tr(context, 'التاجر: ${o.str('merchant')}', 'Seller: ${o.str('merchant')}'),
            if (o.str('customer').isNotEmpty) tr(context, 'العميل: ${o.str('customer')}', 'Customer: ${o.str('customer')}'),
            if (o.str('courier').isNotEmpty) tr(context, 'المندوب: ${o.str('courier')}', 'Courier: ${o.str('courier')}'),
            if (managers.isNotEmpty) tr(context, 'مدير الحركة: $managers', 'Manager: $managers'),
          ].join(' · '),
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        Text(
          '${_since(o.integer('minutes'))}${o.flag('cash') ? tr(context, ' · كاش', ' · cash') : ''}',
          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        if (stuck) ...[
          const SizedBox(height: 8),
          OpsNote(o.str('stuckLabel'), tone: OpsTone.danger, margin: EdgeInsets.zero),
          const SizedBox(height: 8),
          OpsButton(
            label: tr(context, 'نبّه المسئولين', 'Alert those in charge'),
            icon: Icons.campaign_outlined,
            kind: OpsButtonKind.warning,
            busy: _busy.contains(id),
            onPressed: () => _ping(o),
          ),
        ],
      ]),
    );
  }
}
