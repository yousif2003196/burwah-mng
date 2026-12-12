import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart' show callPhone;

/// المدير التنفيذي: تفاصيل طلب من صفحة المتابعة (عرض بس): العميل والمحلات
/// والمندوب بتليفوناتهم، والمسئول عنه دلوقتي، وخط سير الطلب.
class HeadOrderDetailsSheet extends StatefulWidget {
  const HeadOrderDetailsSheet({super.key, required this.orderId});

  final int orderId;

  @override
  State<HeadOrderDetailsSheet> createState() => _HeadOrderDetailsSheetState();
}

class _HeadOrderDetailsSheetState extends State<HeadOrderDetailsSheet> {
  Map<String, dynamic>? _order;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    final r = await OpsApi.guard(
        () async => asJson(await sl<OpsApi>().get('api/BossOfSupervisor/oversight/orders/${widget.orderId}')));
    if (!mounted) return;
    setState(() => r.fold((f) => _error = f.message, (o) => _order = o));
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return OpsSheetBody(
      title: tr(context, 'طلب #${widget.orderId}', 'Order #${widget.orderId}'),
      subtitle: o == null ? null : '${o.str('statusAr')} · ${o.str('governorate')}',
      icon: Icons.receipt_long_outlined,
      children: [
        if (_error != null)
          OpsErrorView(message: _error!, onRetry: _load)
        else if (o == null)
          const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
        else
          ..._details(o),
      ],
      actions: [
        OpsButton(label: tr(context, 'قفل', 'Close'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(context)),
      ],
    );
  }

  List<Widget> _details(Map<String, dynamic> o) {
    final customer = o.objOrNull('customer');
    final courier = o.objOrNull('courier');
    final deposit = o.dbl('deposit');
    final people = o.objs('responsiblePeople');
    return [
      if (o.str('stuckLabel').isNotEmpty) OpsNote(o.str('stuckLabel'), tone: OpsTone.danger),
      Row(children: [
        Expanded(child: OpsInfo(tr(context, 'الإجمالي', 'Total'), money(o.dbl('total')))),
        Expanded(
          child: OpsInfo(tr(context, 'الدفع', 'Payment'),
              o.flag('cash') ? tr(context, 'عند الاستلام', 'On delivery') : tr(context, 'إلكتروني', 'Online')),
        ),
        if (deposit > 0) Expanded(child: OpsInfo(tr(context, 'العربون', 'Deposit'), money(deposit))),
      ]),
      const SizedBox(height: 8),
      if (customer != null) _party(Icons.person_outline, tr(context, 'العميل', 'Customer'), customer),
      for (final s in o.objs('stores')) _party(Icons.storefront_outlined, tr(context, 'المحل', 'Store'), s),
      if (courier != null)
        _party(Icons.delivery_dining_outlined, tr(context, 'المندوب', 'Courier'), courier)
      else if (!o.flag('isPickup'))
        OpsNote(tr(context, 'لسه مفيش مندوب على الطلب', 'No courier yet'), tone: OpsTone.warning),
      if (o.flag('isPickup'))
        OpsNote(tr(context, 'العميل هيستلم من المحل بنفسه', 'Customer pickup'))
      else if (o.str('address').isNotEmpty)
        OpsNote(tr(context, 'عنوان التسليم: ${o.str('address')}', 'Deliver to: ${o.str('address')}')),
      OpsSectionTitle(tr(context, 'المنتجات', 'Items')),
      for (final i in o.objs('items'))
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Expanded(
              child: Text('${i.str('name', '—')} × ${i.integer('quantity')}',
                  style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
            ),
            Text(money(i.dbl('price')), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
          ]),
        ),
      if (o.flag('active')) ...[
        OpsSectionTitle(tr(context, 'المسئول عنه دلوقتي', 'In charge now')),
        if (people.isEmpty)
          OpsNote(tr(context, 'مفيش حد مسئول غيرك (${o.str('responsible')})', 'Nobody but you (${o.str('responsible')})'),
              tone: OpsTone.warning)
        else
          for (final p in people) _party(Icons.support_agent_outlined, p.str('roleAr'), p),
      ],
      OpsSectionTitle(tr(context, 'خط سير الطلب', 'Timeline')),
      for (final s in o.objs('timeline')) _step(s),
    ];
  }

  Widget _party(IconData icon, String label, Map<String, dynamic> p) {
    final phone = p.str('phone');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Icon(icon, size: 20, color: AppColors.primaryDark),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.str('name', '—'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
            Text([label, p.str('governorate'), phone].where((t) => t.isNotEmpty && t != '—').join(' · '),
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ]),
        ),
        if (phone.isNotEmpty)
          IconButton(
            tooltip: tr(context, 'اتصال', 'Call'),
            icon: Icon(Icons.call_outlined, size: 20, color: AppColors.success),
            onPressed: () => callPhone(context, phone),
          ),
      ]),
    );
  }

  Widget _step(Map<String, dynamic> s) {
    final at = s.date('at');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 4), child: Icon(Icons.circle, size: 9, color: AppColors.primaryDark)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.str('title'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
            if (s.str('note').isNotEmpty) Text(s.str('note'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (at != null) Text('${dateOf(at)} ${timeOf(at)}', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ]),
        ),
      ]),
    );
  }
}
