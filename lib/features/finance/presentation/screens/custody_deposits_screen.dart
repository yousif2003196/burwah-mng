import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/finance/data/datasources/custody_deposits_api.dart';

/// المشرف المالي: إيداعات العهدة اللي مشرفين المناديب ودعوها في حساب الشركة.
/// بيطابق المبلغ مع الإيصال ومع العهدة المسجّلة، ويأكّد أو يرفض بسبب.
class CustodyDepositsScreen extends StatefulWidget {
  const CustodyDepositsScreen({super.key});

  @override
  State<CustodyDepositsScreen> createState() => _CustodyDepositsScreenState();
}

class _CustodyDepositsScreenState extends State<CustodyDepositsScreen> {
  static const _tabs = [('pending', 'بيتراجع'), ('confirmed', 'اتأكّد'), ('rejected', 'اترفض')];

  final _api = CustodyDepositsApi();
  String _status = 'pending';
  CustodyDepositsPage? _page;
  String? _error;
  bool _loading = true;
  int? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _api.list(status: _status);
      if (!mounted) return;
      setState(() {
        _page = page;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is StateError ? e.message : 'تعذر تحميل الإيداعات';
        _loading = false;
      });
    }
  }

  Future<void> _run(CustodyDeposit d, Future<String> Function() call) async {
    setState(() => _busyId = d.id);
    try {
      final msg = await call();
      if (!mounted) return;
      AppSnackBar.showSuccess(context, msg);
      await _load();
    } catch (e) {
      if (mounted) AppSnackBar.showError(context, e is StateError ? e.message : 'تعذر تنفيذ الطلب');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _confirm(CustodyDeposit d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد الإيداع'),
        content: Text(
          'تأكيد إيداع ${_money(d.amount)} ج.م من ${d.supervisorName}؟\n'
          'رقم العملية: ${d.referenceNumber}\n'
          '${d.matches ? 'المبلغ مطابق للعهدة المسجّلة.' : 'تنبيه: المبلغ أكبر من العهدة المسجّلة (${_money(d.recordedCustody)} ج.م).'}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (ok == true) await _run(d, () => _api.confirm(d.id));
  }

  Future<void> _reject(CustodyDeposit d) async {
    final controller = TextEditingController();
    String? error;
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setLocal) => AlertDialog(
          title: const Text('رفض الإيداع'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('المبلغ هيرجع على عهدة المشرف.', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                maxLines: 3,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: 'سبب الرفض',
                  errorText: error,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () {
                final v = controller.text.trim();
                if (v.length < 3) {
                  setLocal(() => error = 'اكتب سبب الرفض');
                  return;
                }
                Navigator.pop(c, v);
              },
              child: const Text('رفض'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason != null) await _run(d, () => _api.reject(d.id, reason));
  }

  Future<void> _openReceipt(CustodyDeposit d) async {
    if (d.receiptUrl.isEmpty) return;
    if (d.isPdf) {
      final ok = await launchUrl(Uri.parse(d.receiptUrl), mode: LaunchMode.externalApplication);
      if (!ok && mounted) AppSnackBar.showError(context, 'تعذر فتح الإيصال');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: InteractiveViewer(
          child: Image.network(d.receiptUrl, fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Padding(
                  padding: EdgeInsets.all(24), child: Text('تعذر تحميل الصورة'))),
        ),
      ),
    );
  }

  static String _money(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  static String _date(DateTime? d) => d == null
      ? ''
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('إيداعات العهدة')),
        body: Column(
          children: [
            if (page != null && page.pending > 0)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'بيتراجع: ${page.pending} إيداع بإجمالي ${_money(page.pendingAmount)} ج.م',
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.ink),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedButton<String>(
                segments: [for (final t in _tabs) ButtonSegment(value: t.$1, label: Text(t.$2))],
                selected: {_status},
                onSelectionChanged: (v) {
                  setState(() => _status = v.first);
                  _load();
                },
              ),
            ),
            Expanded(child: _body(page)),
          ],
        ),
      ),
    );
  }

  Widget _body(CustodyDepositsPage? page) {
    if (_loading && page == null) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          TextButton(onPressed: _load, child: const Text('حاول تاني')),
        ]),
      );
    }
    final items = page?.items ?? const <CustodyDeposit>[];
    return RefreshIndicator(
      onRefresh: _load,
      child: items.isEmpty
          ? ListView(children: const [
              SizedBox(height: 120),
              Center(child: Text('مفيش إيداعات هنا')),
            ])
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _card(items[i]),
            ),
    );
  }

  Widget _row(String label, String value, {Color? color}) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Text('$label: ', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Expanded(
            child: Text(value,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color ?? AppColors.ink)),
          ),
        ]),
      );

  Widget _card(CustodyDeposit d) {
    final busy = _busyId == d.id;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: d.status == 'pending' && !d.matches ? AppColors.danger : AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(d.supervisorName.isEmpty ? 'مشرف المناديب' : d.supervisorName,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
            ),
            Text('${_money(d.amount)} ج.م',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
          ]),
          if (d.governorate.isNotEmpty) _row('المحافظة', d.governorate),
          if (d.supervisorPhone.isNotEmpty) _row('الموبايل', d.supervisorPhone),
          _row('رقم العملية', d.referenceNumber),
          _row('تاريخ الإيداع', _date(d.depositDate)),
          if (d.status == 'pending')
            _row('العهدة المسجّلة', '${_money(d.recordedCustody)} ج.م',
                color: d.matches ? null : AppColors.danger),
          if (d.merchantsAmount > 0 || d.appAmount > 0)
            _row('التوزيع', 'للتجار ${_money(d.merchantsAmount)} • للتطبيق ${_money(d.appAmount)}'),
          if (d.couriers.isNotEmpty)
            _row('من المناديب',
                d.couriers.map((c) => '${c['name'] ?? ''} (${_money(CustodyDepositNum.n(c['amount']))})').join('، ')),
          if (d.status == 'rejected' && d.rejectReason.isNotEmpty)
            _row('سبب الرفض', d.rejectReason, color: AppColors.danger),
          const SizedBox(height: 10),
          Row(children: [
            if (d.receiptUrl.isNotEmpty)
              TextButton.icon(
                onPressed: () => _openReceipt(d),
                icon: Icon(d.isPdf ? Icons.picture_as_pdf_outlined : Icons.receipt_long_outlined, size: 18),
                label: const Text('الإيصال'),
              ),
            const Spacer(),
            if (d.status == 'pending') ...[
              if (busy)
                const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
              else ...[
                OutlinedButton(
                  onPressed: _busyId == null ? () => _reject(d) : null,
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                  child: const Text('رفض'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busyId == null ? () => _confirm(d) : null,
                  child: const Text('تأكيد'),
                ),
              ],
            ],
          ]),
        ],
      ),
    );
  }
}

/// تحويل رقم من JSON.
class CustodyDepositNum {
  static double n(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
}
