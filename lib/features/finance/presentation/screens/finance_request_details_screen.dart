import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// المراجعة الكاملة لطلب مالي (`api/Settlements/requests/{id}`): المستلم ورصيد محفظته،
/// العنصر المرتبط (طلب/خدمة/منتج/إعلان) وأطرافه، سجل الطلب، وطلبات تانية لنفس المستلم.
/// المشرف المالي بيشوفها قبل ما يبعت الطلب للأدمن.
class FinanceRequestDetailsScreen extends StatefulWidget {
  const FinanceRequestDetailsScreen({super.key, required this.id});

  final int id;

  @override
  State<FinanceRequestDetailsScreen> createState() => _FinanceRequestDetailsScreenState();
}

class _FinanceRequestDetailsScreenState extends State<FinanceRequestDetailsScreen> {
  OpsApi get _api => sl<OpsApi>();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _d = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _d.isEmpty;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get('api/Settlements/requests/${widget.id}')));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (d) => setState(() {
        _loading = false;
        _d = d;
      }),
    );
  }

  String _egp(double v) => '${money(v)} ${tr(context, 'ج.م', 'EGP')}';

  (String, OpsTone) _status(String s) => switch (s) {
        'executed' => (tr(context, 'اتنفذ', 'Executed'), OpsTone.success),
        'rejected' => (tr(context, 'مرفوض', 'Rejected'), OpsTone.danger),
        _ => (tr(context, 'مستني', 'Pending'), OpsTone.warning),
      };

  void _copy(String text) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'اتنسخ', 'Copied'))));
  }

  Widget _row(String label, String value, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(label, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary))),
          Expanded(child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color ?? AppColors.ink))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'مراجعة الطلب #${widget.id}', 'Request #${widget.id}'),
      subtitle: _d.isEmpty ? null : _d.str('kindText'),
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
              _main(),
              _recipient(),
              _link(),
              _parties(),
              _history(),
              _others(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _main() {
    final (label, tone) = _status(_d.str('status'));
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_egp(_d.dbl('amount')), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink))),
          OpsBadge(label, tone: tone),
        ]),
        const SizedBox(height: 8),
        if (_d.str('title').isNotEmpty) _row(tr(context, 'العنوان', 'Title'), _d.str('title')),
        _row(tr(context, 'السبب', 'Reason'), _d.str('reason').isEmpty ? '-' : _d.str('reason')),
        _row(tr(context, 'المرجع', 'Reference'), _d.str('reference').isEmpty ? '-' : _d.str('reference')),
        _row(tr(context, 'طالبه', 'Requested by'), _d.str('requestedByName')),
        _row(tr(context, 'التاريخ', 'Date'), '${dateOf(_d.date('createdAt'))} ${timeOf(_d.date('createdAt'))}'),
        if (_d.str('reviewNote').isNotEmpty) _row(tr(context, 'ملاحظة المراجعة', 'Review note'), _d.str('reviewNote')),
      ]),
    );
  }

  Widget _recipient() {
    final r = _d.objOrNull('recipient');
    if (r == null) {
      return OpsNote(tr(context, 'المستلم مش موجود في النظام', 'Recipient not found'));
    }
    final frozen = r.flag('frozen');
    final deleted = r.flag('deleted');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      OpsSectionTitle(tr(context, 'الجهة اللي هتستلم', 'Recipient')),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(r.str('name'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink))),
            OpsBadge(r.str('roleText')),
          ]),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _copy(r.str('phone')),
            child: _row(tr(context, 'الموبايل', 'Phone'), r.str('phone').isEmpty ? '-' : '${r.str('phone')}  ⧉'),
          ),
          _row(tr(context, 'رصيد المحفظة', 'Wallet balance'), _egp(r.dbl('walletBalance'))),
          _row(tr(context, 'عضو من', 'Joined'), dateOf(r.date('joinedAt'))),
          if (frozen || deleted)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, children: [
                if (frozen) OpsBadge(tr(context, 'الحساب متجمد', 'Frozen'), tone: OpsTone.warning),
                if (deleted) OpsBadge(tr(context, 'الحساب محذوف', 'Deleted'), tone: OpsTone.danger),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _link() {
    final l = _d.objOrNull('link');
    if (l == null || l.isEmpty) {
      return OpsNote(tr(context, 'الطلب ده مش مربوط بطلب توصيل أو خدمة أو منتج أو إعلان.', 'Not linked to an item.'));
    }
    final items = l.objs('items');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      OpsSectionTitle(tr(context, 'العنصر المرتبط', 'Linked item')),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.str('title'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 6),
          if (l.str('status').isNotEmpty) _row(tr(context, 'الحالة', 'Status'), l.str('status')),
          _row(tr(context, 'القيمة', 'Value'), _egp(l.dbl('total'))),
          if (l.str('payment').isNotEmpty) _row(tr(context, 'الدفع', 'Payment'), l.str('payment')),
          if (l.dbl('paidFromWallet') > 0) _row(tr(context, 'اتدفع من المحفظة', 'Paid from wallet'), _egp(l.dbl('paidFromWallet'))),
          if (l.dbl('refunded') > 0) _row(tr(context, 'اترجع قبل كده', 'Already refunded'), _egp(l.dbl('refunded')), color: AppColors.dangerDark),
          if (l.date('createdAt') != null) _row(tr(context, 'اتعمل', 'Created'), '${dateOf(l.date('createdAt'))} ${timeOf(l.date('createdAt'))}'),
          if (l.date('deliveredAt') != null) _row(tr(context, 'اتسلم', 'Delivered'), dateOf(l.date('deliveredAt'))),
          if (l.date('completedAt') != null) _row(tr(context, 'خلص', 'Completed'), dateOf(l.date('completedAt'))),
          if (l.date('cancelledAt') != null) _row(tr(context, 'اتلغى', 'Cancelled'), dateOf(l.date('cancelledAt')), color: AppColors.dangerDark),
          if (l.str('dropoffAddress').isNotEmpty) _row(tr(context, 'عنوان التسليم', 'Drop-off'), l.str('dropoffAddress')),
          if (l.str('address').isNotEmpty) _row(tr(context, 'العنوان', 'Address'), l.str('address')),
          if (l.str('description').isNotEmpty) _row(tr(context, 'الوصف', 'Description'), l.str('description')),
          if (items.isNotEmpty) ...[
            const Divider(height: 18),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('${i.integer('quantity')} × ${i.str('name')} · ${_egp(i.dbl('price'))} · ${i.str('status')}',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              ),
          ],
        ]),
      ),
    ]);
  }

  Widget _parties() {
    final parties = _d.objs('parties');
    if (parties.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      OpsSectionTitle(tr(context, 'أطراف العنصر', 'Parties')),
      for (final p in parties)
        OpsCard(
          borderColor: p.flag('isRecipient') ? AppColors.successDark : null,
          onTap: () => _copy(p.str('phone')),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.str('name'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                Text('${p.str('roleText')} · ${p.str('phone')}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ]),
            ),
            if (p.flag('isRecipient')) OpsBadge(tr(context, 'المستلم', 'Recipient'), tone: OpsTone.success),
          ]),
        ),
    ]);
  }

  Widget _history() {
    final h = _d.objs('history');
    if (h.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      OpsSectionTitle(tr(context, 'اللي حصل على الطلب', 'What happened')),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final e in h)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e.str('subject')} · ${e.str('by')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                if (e.str('details').isNotEmpty) Text(e.str('details'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text('${dateOf(e.date('at'))} ${timeOf(e.date('at'))}', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _others() {
    final o = _d.objs('otherRequestsForRecipient');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      OpsSectionTitle(tr(context, 'طلبات تانية لنفس المستلم (90 يوم)', 'Other requests (90 days)')),
      if (o.isEmpty)
        OpsNote(tr(context, 'مفيش طلبات تانية لنفس الشخص.', 'None.'))
      else
        for (final x in o)
          OpsCard(
            onTap: () => pushPage<void>(context, FinanceRequestDetailsScreen(id: x.integer('id'))),
            child: Row(children: [
              Expanded(
                child: Text('#${x.integer('id')} · ${_egp(x.dbl('amount'))} · ${x.str('reference')}\n${dateOf(x.date('createdAt'))}',
                    style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
              ),
              OpsBadge(_status(x.str('status')).$1, tone: _status(x.str('status')).$2),
            ]),
          ),
    ]);
  }
}
