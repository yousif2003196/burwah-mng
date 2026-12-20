import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';

/// The merchant's latest orders from the server (order number, customer,
/// stage, payment, and the value of what the merchant sold in it).
/// A running order can be cancelled here at any stage with a reason, and the
/// banner on top shows how many orders the merchant cancelled after accepting.
class MerchantOrdersScreen extends StatefulWidget {
  const MerchantOrdersScreen({super.key, required this.merchantId, required this.merchantName});

  final int merchantId;
  final String merchantName;

  @override
  State<MerchantOrdersScreen> createState() => _MerchantOrdersScreenState();
}

class _MerchantOrdersScreenState extends State<MerchantOrdersScreen> {
  List<Map<String, dynamic>> _orders = const [];
  List<Map<String, dynamic>> _cancellations = const [];
  int _merchantCancellations = 0;
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  int? _cancelling;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static List<Map<String, dynamic>> _list(Object? raw) =>
      raw is List ? [for (final e in raw) if (e is Map) Map<String, dynamic>.from(e)] : const [];

  Future<void> _load() async {
    try {
      final page = await MerchantsApi.ordersPage(widget.merchantId);
      if (!mounted) return;
      setState(() {
        _orders = _list(page['data']);
        _cancellations = _list(page['cancellations']);
        _merchantCancellations = (page['merchantCancellationsCount'] as num?)?.toInt() ?? 0;
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = MerchantsApi.messageOf(error);
      });
    }
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.dangerDark : AppColors.successDark,
      ));
  }

  Future<void> _cancel(Map<String, dynamic> o) async {
    final id = (o['id'] as num?)?.toInt();
    if (id == null || _cancelling != null) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelOrderDialog(orderId: id, stage: '${o['stage'] ?? ''}'),
    );
    if (reason == null || !mounted) return;
    setState(() => _cancelling = id);
    try {
      final r = await MerchantsApi.cancelOrder(id, reason);
      if (!mounted) return;
      final refund = (r['walletRefund'] as num?)?.toDouble() ?? 0;
      final card = r['cardRefundManual'] == true;
      // Nothing is cancelled yet: the finance supervisor executes the request.
      _snack([
        '${r['message'] ?? 'اتبعت طلب الإلغاء للمشرف المالي'}',
        if (refund > 0) 'بعد موافقته هيرجع للعميل ${_money(refund)} ج.م في محفظته',
        if (card) 'الطلب مدفوع بالفيزا: رد المبلغ يدوي من Paymob بعد الموافقة',
      ].join('\n'));
      await _load();
    } on Object catch (error) {
      if (mounted) _snack(MerchantsApi.messageOf(error), error: true);
    } finally {
      if (mounted) setState(() => _cancelling = null);
    }
  }

  void _showCancellations() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: [
                Text('إلغاءات الطلبات', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.ink)),
                const SizedBox(height: 4),
                Text('التاجر ألغى $_merchantCancellations طلب بعد ما قبلها',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                if (_cancellations.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('مفيش إلغاءات', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  for (final c in _cancellations) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _pill(
                                c['by'] == 'merchant' ? 'ألغاه التاجر' : 'ألغاه المشرف',
                                c['by'] == 'merchant' ? AppColors.dangerDark : AppColors.infoDark,
                                c['by'] == 'merchant' ? AppColors.dangerLight : AppColors.infoLight,
                              ),
                              const Spacer(),
                              Text(_date(c['at']), style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('${c['note'] ?? ''}', style: TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.ink)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static (String, Color, Color) _status(String raw) => switch (raw) {
        'Delivered' => ('اتسلّم', AppColors.successDark, AppColors.successLight),
        'Cancelled' => ('ملغي', AppColors.dangerDark, AppColors.dangerLight),
        // The customer didn't receive a cash / pickup order: cash is locked on their account.
        'NoShow' => ('ماتستلمش', AppColors.dangerDark, AppColors.dangerLight),
        'OutForDelivery' || 'Shipped' => ('في الطريق', AppColors.infoDark, AppColors.infoLight),
        'Processing' => ('بيتجهّز', AppColors.warningDark, AppColors.warningLight),
        'PendingAdminApproval' => ('بانتظار الموافقة', AppColors.warningDark, AppColors.warningLight),
        _ => ('جديد', AppColors.infoDark, AppColors.infoLight),
      };

  static String _payment(String raw) => switch (raw) {
        'CreditCard' => 'فيزا',
        'InstaPay' => 'محفظة',
        _ => 'كاش',
      };

  static String _group(String raw) => switch (raw) {
        'Delivered' => 'done',
        'Cancelled' || 'NoShow' => 'cancelled',
        _ => 'open',
      };

  static String _date(Object? raw) {
    final t = '${raw ?? ''}'.trim();
    if (t.isEmpty) return '';
    final zoned = t.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t);
    final d = DateTime.tryParse(zoned ? t : '${t}Z')?.toLocal();
    if (d == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  static String _money(Object? v) {
    final n = v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    return n.truncateToDouble() == n ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
  }

  static Widget _pill(String text, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: fg)),
      );

  @override
  Widget build(BuildContext context) {
    final visible = _filter == 'all'
        ? _orders
        : _orders.where((o) => _group('${o['status']}') == _filter).toList();
    final delivered = _orders.where((o) => o['status'] == 'Delivered');
    final sales = delivered.fold<double>(0, (sum, o) => sum + ((o['total'] as num?)?.toDouble() ?? 0));
    int count(String f) => f == 'all' ? _orders.length : _orders.where((o) => _group('${o['status']}') == f).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          centerTitle: true,
          title: Column(
            children: [
              const Text('طلبات التاجر', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              Text(widget.merchantName, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ],
          ),
        ),
        body: BrandRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (_loading)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))
              else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _Stat(label: 'آخر الطلبات', value: '${_orders.length}')),
                      Expanded(child: _Stat(label: 'اتسلّمت', value: '${delivered.length}')),
                      Expanded(child: _Stat(label: 'مبيعات المسلّم', value: '${_money(sales)} ج.م')),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _cancellationsBanner(),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final f in const [('all', 'الكل'), ('open', 'جارية'), ('done', 'اتسلّمت'), ('cancelled', 'ملغية')])
                      ChoiceChip(
                        label: Text('${f.$2} (${count(f.$1)})'),
                        selected: _filter == f.$1,
                        onSelected: (_) => setState(() => _filter = f.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 50),
                    child: Column(children: [
                      Icon(Icons.receipt_long_outlined, size: 40, color: AppColors.textMuted),
                      const SizedBox(height: 8),
                      Text('مفيش طلبات هنا', style: TextStyle(color: AppColors.textSecondary)),
                    ]),
                  )
                else
                  for (final o in visible) ...[
                    ScrollFx(child: _orderCard(o)),
                    const SizedBox(height: 8),
                  ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// How many orders the merchant cancelled after accepting; tap for the reasons.
  Widget _cancellationsBanner() {
    final bad = _merchantCancellations > 0;
    final fg = bad ? AppColors.dangerDark : AppColors.successDark;
    final bg = bad ? AppColors.dangerLight : AppColors.successLight;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _showCancellations,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            Icon(bad ? Icons.report_gmailerrorred_rounded : Icons.verified_outlined, color: fg, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                bad ? 'التاجر ألغى $_merchantCancellations طلب بعد ما قبلها' : 'التاجر ما ألغاش أي طلب بعد قبوله',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg),
              ),
            ),
            if (_cancellations.isNotEmpty) ...[
              Text('الأسباب', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: fg)),
              Icon(Icons.chevron_left_rounded, color: fg, size: 18),
            ],
          ],
        ),
      ),
    );
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final (label, fg, bg) = _status('${o['status']}');
    final customer = '${o['customerName'] ?? ''}'.trim();
    final stage = '${o['stage'] ?? ''}'.trim();
    final items = '${o['items'] ?? ''}'.trim();
    final captain = '${o['captainName'] ?? ''}'.trim();
    final note = '${o['note'] ?? ''}'.trim();
    final canCancel = o['canCancel'] == true;
    final cancelPending = o['cancelPending'] == true;
    final busy = _cancelling == (o['id'] as num?)?.toInt();
    final prepLate = o['prepLate'] == true;
    final prepExtensions = (o['prepExtensions'] as num?)?.toInt() ?? 0;
    final prepNote = '${o['prepNote'] ?? ''}'.trim();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.receipt_outlined, color: fg, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('طلب #${o['id']}${customer.isEmpty ? '' : ' • $customer'}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Text(
                      '${_date(o['createdAt'])} • ${_payment('${o['paymentMethod']}')}${o['isPickup'] == true ? ' • استلام من الفرع' : ''}',
                      style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${_money(o['total'])} ج.م',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.ink)),
                  const SizedBox(height: 4),
                  _pill(label, fg, bg),
                ],
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(items, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ],
          if ((canCancel || cancelPending) && stage.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.timelapse_rounded, size: 14, color: AppColors.infoDark),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    captain.isEmpty ? stage : '$stage • المندوب: $captain',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.infoDark),
                  ),
                ),
              ],
            ),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(note, style: TextStyle(fontSize: 11.5, color: AppColors.dangerDark)),
          ],
          // وقت التجهيز اللي التاجر حدده خلص والطلب لسه مش جاهز، والتاجر زوّد كام مرة وقال إيه للعميل.
          if (prepLate || prepExtensions > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.alarm_rounded, size: 14, color: prepLate ? AppColors.dangerDark : AppColors.warningDark),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    [
                      if (prepLate) 'متأخر عن وقت التجهيز',
                      if (prepExtensions > 0) 'التاجر زوّد الوقت $prepExtensions مرة',
                    ].join(' • '),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: prepLate ? AppColors.dangerDark : AppColors.warningDark,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (prepNote.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('رسالة التاجر للعميل: $prepNote', style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ],
          if (cancelPending) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _pill('طلب الإلغاء عند المشرف المالي', AppColors.warningDark, AppColors.warningLight),
            ),
          ],
          if (canCancel) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => _cancel(o),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.dangerDark,
                  side: BorderSide(color: AppColors.dangerDark.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  visualDensity: VisualDensity.compact,
                ),
                icon: busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cancel_outlined, size: 16),
                label: const Text('إلغاء الطلب', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks for the reason (required) before cancelling; pops the reason.
class _CancelOrderDialog extends StatefulWidget {
  const _CancelOrderDialog({required this.orderId, required this.stage});

  final int orderId;
  final String stage;

  @override
  State<_CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _reason.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'لازم تكتب سبب الإلغاء');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text('إلغاء الطلب #${widget.orderId}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.stage.isNotEmpty)
              Text('الطلب دلوقتي: ${widget.stage}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            Text(
              'طلب الإلغاء هيروح للمشرف المالي. بعد موافقته بس هيتلغي الطلب كله، ويتبلغ العميل والتاجر والمندوب بالسبب، ويرجع للعميل اللي دفعه من محفظته.',
              style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.ink),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              autofocus: true,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                hintText: 'سبب الإلغاء (هيوصل للعميل)',
                errorText: _error,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('رجوع')),
          FilledButton(
            onPressed: _confirm,
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerDark),
            child: const Text('ابعت للمشرف المالي'),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.ink)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
      ],
    );
  }
}
