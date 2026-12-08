import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// المدير التنفيذي: متابعة لحظية للطلبات الشغالة في كل المحافظات (عرض بس).
/// فوق: إجمالي الشغال والمتعطل وسبب التعطيل، وكل محافظة برقمها. تحت: الطلبات
/// المتعطلة (أو كل الشغال)، وزرار «نبّه المسئولين» بيبعت لمشرفين المناديب
/// ومدير الحركة في محافظة الطلب. بتتحدث لوحدها كل 30 ثانية.
class HeadOrdersMonitorScreen extends StatefulWidget {
  const HeadOrdersMonitorScreen({super.key});

  @override
  State<HeadOrdersMonitorScreen> createState() => _HeadOrdersMonitorScreenState();
}

class _HeadOrdersMonitorScreenState extends State<HeadOrdersMonitorScreen> {
  static const _base = 'api/BossOfSupervisor/oversight/orders';
  OpsApi get _api => sl<OpsApi>();

  int? _gov;
  bool _stuckOnly = true;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = const {};
  Timer? _timer;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = _data.isEmpty;
        _error = null;
      });
    }
    final r = await OpsApi.guard(() async =>
        asJson(await _api.get(_base, query: {'governorateId': _gov, 'filter': _stuckOnly ? 'stuck' : 'active'})));
    if (!mounted) return;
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
        _data = data;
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
        subtitle: tr(sheet, 'لمشرفين المناديب في ${o.str('governorate')} ومدير الحركة بتاعهم',
            'To the couriers supervisors in ${o.str('governorate')} and their traffic manager'),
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
    final items = _data.objs('items');
    return OpsPage(
      title: tr(context, 'متابعة الطلبات', 'Orders monitor'),
      subtitle: tr(context, 'الطلبات الشغالة في كل المحافظات · بتتحدث كل 30 ثانية', 'Active orders everywhere · refreshes every 30s'),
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
                  if (_gov == null) return;
                  setState(() => _gov = null);
                  _load();
                }),
                for (final g in govs)
                  if (g.intOrNull('governorateId') != null)
                    OpsChipData(
                      '${g.str('governorate')} ${g.integer('stuck') > 0 ? '⚠️${g.integer('stuck')}' : ''}'.trim(),
                      count: g.integer('active'),
                      selected: _gov == g.intOrNull('governorateId'),
                      onTap: () {
                        setState(() => _gov = g.intOrNull('governorateId'));
                        _load();
                      },
                    ),
              ]),
              OpsSegmented(
                labels: [tr(context, 'المتعطلة بس', 'Stuck only'), tr(context, 'كل الشغال', 'All active')],
                index: _stuckOnly ? 0 : 1,
                onChanged: (i) {
                  if ((i == 0) == _stuckOnly) return;
                  setState(() => _stuckOnly = i == 0);
                  _load();
                },
              ),
              if (items.isEmpty)
                OpsEmpty(
                  text: _stuckOnly
                      ? tr(context, 'مفيش طلبات متعطلة دلوقتي 👌', 'Nothing stuck right now')
                      : tr(context, 'مفيش طلبات شغالة', 'No active orders'),
                  icon: Icons.task_alt_rounded,
                )
              else
                for (final o in items) _card(o),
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
    return OpsCard(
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
            if (o.str('courier').isNotEmpty) tr(context, 'المندوب: ${o.str('courier')}', 'Courier: ${o.str('courier')}'),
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
