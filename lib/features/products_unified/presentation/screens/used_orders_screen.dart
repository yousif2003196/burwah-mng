import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

typedef _Json = Map<String, dynamic>;

const _base = 'api/UsedOrders';

/// طلبات فيها منتجات مستعملة مستنية موافقة مشرف المستعمل قبل ما توصل للبائع.
/// المشرف بيشوف طلبات منطقته (المشرف العام: المناطق اللي ملهاش مشرف). لو محدش رد خلال 24 ساعة
/// الطلب بيتلغي لوحده والمبلغ بيرجع للمشتري.
class UsedOrdersScreen extends StatefulWidget {
  const UsedOrdersScreen({super.key, this.focusOrderId});

  /// الطلب اللي الإشعار فتح عليه (بيتعلّم في القايمة).
  final int? focusOrderId;

  @override
  State<UsedOrdersScreen> createState() => _UsedOrdersScreenState();
}

class _UsedOrdersScreenState extends State<UsedOrdersScreen> {
  OpsApi get _api => sl<OpsApi>();

  bool _loading = true;
  String? _error;
  List<_Json> _items = const [];
  int? _busyId;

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
    final result = await OpsApi.guard(() async => asJsonList(await _api.get(_base)));
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (list) => setState(() {
        _loading = false;
        _items = list;
      }),
    );
  }

  Future<void> _act(int orderId, String path, [Object? body]) async {
    setState(() => _busyId = orderId);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('$_base/$orderId/$path', body));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busyId = null);
    if (ok) _load();
  }

  Future<void> _reject(int orderId) async {
    final reason = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'رفض الطلب #$orderId', 'Reject order #$orderId'),
        subtitle: tr(sheet, 'الطلب هيتلغي والمبلغ هيرجع للمشتري', 'The order is cancelled and the buyer refunded'),
        icon: Icons.block_outlined,
        iconTone: OpsTone.danger,
        actions: [
          OpsButton(
            label: tr(sheet, 'ارفض الطلب', 'Reject order'),
            icon: Icons.block_outlined,
            kind: OpsButtonKind.danger,
            onPressed: () => Navigator.pop(sheet, true),
          ),
          OpsButton(label: tr(sheet, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
        children: [
          OpsNote(tr(sheet, 'المشتري هيوصله إشعار بالسبب. البائع عمره ما شاف الطلب، فمش هيوصله حاجة.',
              'The buyer is told the reason. The seller never saw the order, so he hears nothing.')),
          OpsField(
            label: tr(sheet, 'سبب الرفض', 'Reason'),
            controller: reason,
            hint: tr(sheet, 'مثلاً: المنتج مش مطابق لشروط المستعمل', 'e.g. the item does not meet the used-goods rules'),
            maxLines: 3,
          ),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (ok != true || !mounted) return;
    await _act(orderId, 'reject', {'reason': text});
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'طلبات المستعمل', 'Used-goods orders'),
      subtitle: tr(context, 'وافق أو ارفض قبل ما توصل للبائع', 'Approve or reject before the seller gets them'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsNote(tr(context, 'لو ما ردّتش على الطلب خلال 24 ساعة هيتلغي لوحده ويرجع المبلغ للمشتري.',
                'Unanswered for 24 hours, an order cancels itself and the buyer is refunded.')),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش طلبات مستنية موافقتك 👌', 'Nothing waiting for you'), icon: Icons.task_alt_rounded)
            else
              for (final row in _items) _card(row),
          ],
        ),
      ),
    );
  }

  /// الوقت الباقي قبل ما الطلب يتلغي لوحده (بساعة السيرفر).
  String _left(BuildContext context, _Json d) {
    final deadline = d.date('deadline');
    final now = d.date('serverTime') ?? DateTime.now().toUtc();
    if (deadline == null) return '';
    final left = deadline.difference(now);
    if (left.isNegative) return tr(context, 'هيتلغي دلوقتي', 'Cancelling now');
    final h = left.inHours;
    final m = left.inMinutes % 60;
    return h > 0 ? tr(context, 'باقي $h س $m د', '${h}h ${m}m left') : tr(context, 'باقي $m د', '${m}m left');
  }

  Widget _card(_Json d) {
    final id = d.integer('id');
    final items = asJsonList(d['items']);
    final busy = _busyId == id;
    final hand = d.str('deliveryMethod') == 'hand';
    final first = items.isEmpty ? const <String, dynamic>{} : items.first;
    final image = first.str('image');
    return OpsCard(
      focused: widget.focusOrderId == id,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 64,
              height: 64,
              child: image.isEmpty
                  ? ColoredBox(color: AppColors.infoLight, child: Icon(Icons.inventory_2_outlined, color: AppColors.textMuted))
                  : Image.network(image, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, color: AppColors.textMuted)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(context, 'طلب #$id · ${money(d.dbl('total'))}', 'Order #$id · ${money(d.dbl('total'))}'),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
              const SizedBox(height: 2),
              Text(tr(context, 'المشتري: ${d.str('buyerName', '—')}', 'Buyer: ${d.str('buyerName', '—')}'),
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              for (final item in items)
                Text(
                  tr(
                    context,
                    '${item.str('name', '—')} × ${item.integer('quantity')}${item.flag('isUsed') ? ' (مستعمل)' : ''} · البائع: ${item.str('sellerName', '—')}',
                    '${item.str('name', '—')} × ${item.integer('quantity')}${item.flag('isUsed') ? ' (used)' : ''} · Seller: ${item.str('sellerName', '—')}',
                  ),
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                OpsBadge(hand ? tr(context, 'مقابلة يد بيد', 'Meet in person') : tr(context, 'توصيل برواح', 'Browah delivery'),
                    icon: hand ? Icons.handshake_outlined : Icons.delivery_dining_outlined),
                OpsBadge(_left(context, d), icon: Icons.timer_outlined, tone: OpsTone.warning),
                OpsBadge(tr(context, 'اتطلب ${ago(context, d.date('createdAt'))}', 'Ordered ${ago(context, d.date('createdAt'))}'),
                    icon: Icons.schedule),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        OpsButtonRow(children: [
          OpsButton(
            label: tr(context, 'وافق', 'Approve'),
            icon: Icons.check_circle_outline,
            busy: busy,
            onPressed: _busyId == null ? () => _act(id, 'approve') : null,
          ),
          OpsButton(
            label: tr(context, 'ارفض', 'Reject'),
            icon: Icons.block_outlined,
            kind: OpsButtonKind.danger,
            busy: busy,
            onPressed: _busyId == null ? () => _reject(id) : null,
          ),
        ]),
      ]),
    );
  }
}
