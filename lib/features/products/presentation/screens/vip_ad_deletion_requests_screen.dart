import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';

String _serverMessage(Object error, [String fallback = 'حصل خطأ، حاول تاني']) {
  if (error is DioException) {
    final body = error.response?.data;
    final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    if (message.isNotEmpty) return message;
  }
  return fallback;
}

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
String _money(double v) => '${v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2)} ج.م';
String _date(DateTime? d) => d == null
    ? '—'
    : '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// A VIP ad's owner asked to delete it.
class VipAdDeletionRequest {
  VipAdDeletionRequest.fromJson(Map<String, dynamic> j)
      : id = (j['id'] as num).toInt(),
        adId = (j['adId'] as num?)?.toInt() ?? 0,
        title = '${j['title'] ?? ''}',
        image = '${j['image'] ?? ''}',
        adExists = j['adExists'] == true,
        vipWaiting = j['vipWaiting'] == true,
        vipEndsAt = DateTime.tryParse('${j['vipEndsAt']}')?.toLocal(),
        ownerName = '${j['ownerName'] ?? ''}',
        ownerPhone = '${j['ownerPhone'] ?? ''}',
        status = '${j['status'] ?? ''}',
        paid = _num(j['paid']),
        daysUsed = (j['daysUsed'] as num?)?.toInt(),
        refund = _num(j['refund']),
        note = '${j['note'] ?? ''}',
        createdAt = DateTime.tryParse('${j['createdAt']}')?.toLocal(),
        reviewedAt = DateTime.tryParse('${j['reviewedAt']}')?.toLocal();

  final int id;
  final int adId;
  final String title;
  final String image;
  final bool adExists;
  final bool vipWaiting;
  final DateTime? vipEndsAt;
  final String ownerName;
  final String ownerPhone;
  final String status;
  final double? paid;
  final int? daysUsed;

  /// Pending: what would come back if approved now; decided: what was refunded.
  final double? refund;
  final String note;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
}

class VipAdDeletionApi {
  VipAdDeletionApi([ApiConsumer? api]) : _api = api ?? sl<ApiConsumer>(instanceName: 'berwah');

  final ApiConsumer _api;

  Future<(List<VipAdDeletionRequest>, int)> list(String status) async {
    final response = await _api.get<Object>(ApiEndpoints.vipAdDeletions, queryParameters: {'status': status});
    final body = response.data;
    if (body is! Map) throw const FormatException('bad deletion requests');
    final data = body['data'];
    return (
      [
        if (data is List)
          for (final r in data)
            if (r is Map<String, dynamic>) VipAdDeletionRequest.fromJson(r),
      ],
      (body['pending'] as num?)?.toInt() ?? 0,
    );
  }

  Future<int> pendingCount() async => (await list('pending')).$2;

  Future<void> approve(int id, {required bool refund, String note = ''}) => _api.post<Object>(
        ApiEndpoints.vipAdDeletionApprove(id),
        data: {'refund': refund, 'note': note},
      );

  Future<void> reject(int id, String note) => _api.post<Object>(
        ApiEndpoints.vipAdDeletionReject(id),
        data: {'note': note},
      );
}

/// A row at the top of the promotions page: how many VIP delete requests wait, opening their list.
class VipAdDeletionEntry extends StatefulWidget {
  const VipAdDeletionEntry({super.key});

  @override
  State<VipAdDeletionEntry> createState() => _VipAdDeletionEntryState();
}

class _VipAdDeletionEntryState extends State<VipAdDeletionEntry> {
  int? _pending;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final n = await VipAdDeletionApi().pendingCount();
      if (mounted) setState(() => _pending = n);
    } catch (_) {
      // The counter is only an extra; the list still opens.
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _pending ?? 0;
    return Material(
      color: n > 0 ? AppColors.dangerLight : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const VipAdDeletionRequestsScreen()),
          );
          _load();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: n > 0 ? AppColors.dangerBorder : AppColors.cardBorder),
          ),
          child: Row(children: [
            Icon(Icons.delete_sweep_outlined, color: n > 0 ? AppColors.danger : AppColors.primaryDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                n > 0 ? 'طلبات حذف إعلانات VIP ($n بانتظارك)' : 'طلبات حذف إعلانات VIP',
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
            ),
            const Icon(Icons.chevron_left),
          ]),
        ),
      ),
    );
  }
}

/// The VIP ads whose owners asked to delete them. Approving refunds the unused part of the plan (through
/// finance), deletes the ad and gives its VIP place to the next waiting ad; rejecting keeps the ad.
class VipAdDeletionRequestsScreen extends StatefulWidget {
  const VipAdDeletionRequestsScreen({super.key, this.focusAdId});

  /// The ad a notification pointed at: its request comes first and is outlined.
  final int? focusAdId;

  @override
  State<VipAdDeletionRequestsScreen> createState() => _VipAdDeletionRequestsScreenState();
}

class _VipAdDeletionRequestsScreenState extends State<VipAdDeletionRequestsScreen> {
  final _api = VipAdDeletionApi();
  String _status = 'pending';
  List<VipAdDeletionRequest>? _rows;
  String _error = '';
  int? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (rows, _) = await _api.list(_status);
      if (!mounted) return;
      setState(() {
        _rows = focusFirst(rows, widget.focusAdId, (r) => r.adId);
        _error = '';
      });
    } catch (e) {
      if (mounted) setState(() => _error = _serverMessage(e, 'تعذّر تحميل الطلبات'));
    }
  }

  void _snack(String text, {bool ok = true}) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: ok ? AppColors.success : AppColors.danger));

  Future<void> _approve(VipAdDeletionRequest r) async {
    var refund = true;
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('الموافقة على الحذف'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('الإعلان «${r.title}» هيتحذف ومكانه في الـVIP هيروح لأول إعلان مستني.'),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: refund,
                onChanged: (v) => setLocal(() => refund = v ?? true),
                title: Text(r.refund != null && r.refund! > 0
                    ? 'استرداد ${_money(r.refund!)} لمحفظته (عن طريق المالية)'
                    : 'استرداد الجزء الباقي من الباقة'),
              ),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('رجوع')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('احذف الإعلان'),
            ),
          ],
        ),
      ),
    );
    final text = note.text.trim();
    if (ok != true || !mounted) return;
    await _run(r, () => _api.approve(r.id, refund: refund, note: text), 'اتحذف الإعلان وفضي مكانه في الـVIP');
  }

  Future<void> _reject(VipAdDeletionRequest r) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('رفض طلب الحذف'),
        content: TextField(controller: note, decoration: const InputDecoration(labelText: 'السبب (بيوصل لصاحب الإعلان)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('رفض')),
        ],
      ),
    );
    final text = note.text.trim();
    if (ok != true || !mounted) return;
    if (text.isEmpty) return _snack('اكتب سبب الرفض', ok: false);
    await _run(r, () => _api.reject(r.id, text), 'اترفض الطلب والإعلان فضل منشور');
  }

  Future<void> _run(VipAdDeletionRequest r, Future<void> Function() action, String done) async {
    setState(() => _busyId = r.id);
    try {
      await action();
      if (!mounted) return;
      _snack(done);
      await _load();
    } catch (e) {
      if (mounted) _snack(_serverMessage(e), ok: false);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(title: const Text('طلبات حذف إعلانات VIP')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'pending', label: Text('بانتظارك')),
                ButtonSegment(value: 'approved', label: Text('اتحذفت')),
                ButtonSegment(value: 'rejected', label: Text('مرفوضة')),
              ],
              selected: {_status},
              onSelectionChanged: (s) {
                setState(() {
                  _status = s.first;
                  _rows = null;
                });
                _load();
              },
            ),
          ),
          Expanded(
            child: BrandRefreshIndicator(
              onRefresh: _load,
              child: rows == null
                  ? (_error.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(children: [
                          const SizedBox(height: 80),
                          Center(child: Text(_error)),
                          Center(child: TextButton(onPressed: _load, child: const Text('إعادة المحاولة'))),
                        ]))
                  : rows.isEmpty
                      ? ListView(children: [
                          const SizedBox(height: 80),
                          Center(child: Text('مفيش طلبات هنا', style: TextStyle(color: AppColors.textSecondary))),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) => NoticeFocusOutline(
                            focused: widget.focusAdId != null && rows[i].adId == widget.focusAdId,
                            child: _card(rows[i]),
                          ),
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(VipAdDeletionRequest r) {
    Widget line(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 1.5),
          child: Row(children: [
            SizedBox(width: 105, child: Text(a, style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
            Expanded(child: Text(b, style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700))),
          ]),
        );
    final busy = _busyId == r.id;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            if (r.image.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(r.image, width: 56, height: 56, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(width: 56, height: 56)),
              ),
            if (r.image.isNotEmpty) const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.title, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text('AD-${r.adId} · VIP${r.vipWaiting ? ' (مستني مكان)' : ''}',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          line('صاحب الإعلان', [r.ownerName, if (r.ownerPhone.isNotEmpty) r.ownerPhone].join(' · ')),
          line('تاريخ الطلب', _date(r.createdAt)),
          if (r.paid != null) line('ثمن الباقة', _money(r.paid!)),
          if (r.daysUsed != null) line('أيام مستهلكة', '${r.daysUsed}'),
          if (!r.vipWaiting && r.vipEndsAt != null && r.status == 'pending') line('الـVIP بيخلص', _date(r.vipEndsAt)),
          if (r.refund != null) line(r.status == 'pending' ? 'الاسترداد المحسوب' : 'اللي اترد', _money(r.refund!)),
          if (r.note.isNotEmpty) line('ملاحظة المشرف', r.note),
          if (r.status != 'pending') line('اتقرر في', _date(r.reviewedAt)),
          if (r.status == 'pending' && !r.adExists) line('ملحوظة', 'الإعلان مش موجود؛ الموافقة بتقفل الطلب بس'),
          if (r.status == 'pending') ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy ? null : () => _approve(r),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('موافقة وحذف'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _reject(r),
                  child: const Text('رفض'),
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}
