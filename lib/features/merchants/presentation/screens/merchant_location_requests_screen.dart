import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// طلبات التجار لتغيير مكان/عنوان المحل. التاجر ميقدرش يغيّر مكانه بنفسه: مشرف التجار بتاعه يوافق
/// (المكان بيتغير على طول) أو يرفض بسبب التاجر بيقراه. لو التاجر ملوش مشرف شغال الطلب بيوصل لمدير
/// الحركة المسئول عنه، وإلا المدير التنفيذي، فالشاشة دي بتفتح لهم هم كمان من الإشعار.
class MerchantLocationRequestsScreen extends StatefulWidget {
  const MerchantLocationRequestsScreen({super.key, this.focusId});

  /// الطلب اللي الإشعار بيشاور عليه؛ بيظهر الأول لو لسه مستني.
  final int? focusId;

  @override
  State<MerchantLocationRequestsScreen> createState() => _MerchantLocationRequestsScreenState();
}

class _MerchantLocationRequestsScreenState extends State<MerchantLocationRequestsScreen> {
  ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  bool _pending = true;
  List<_LocationRequest> _rows = const [];
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _message(Object error, String fallback) {
    if (error is DioException) {
      final body = error.response?.data;
      final message = body is Map ? body['message'] : null;
      if (message is String && message.trim().isNotEmpty) return message;
    }
    return fallback;
  }

  Future<void> _load() async {
    try {
      final response = await _api.get<Object>(
        ApiEndpoints.merchantLocationRequests,
        queryParameters: {'status': _pending ? 'pending' : 'done'},
      );
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final rows = [
        if (data is List)
          for (final row in data.whereType<Map>()) _LocationRequest.fromJson(row),
      ];
      final focus = widget.focusId;
      if (focus != null) {
        final i = rows.indexWhere((r) => r.id == focus);
        if (i > 0) rows.insert(0, rows.removeAt(i));
      }
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _message(error, 'تعذر تحميل طلبات تغيير العنوان من السيرفر.');
        _loading = false;
      });
    }
  }

  void _switch(bool pending) {
    if (pending == _pending) return;
    setState(() {
      _pending = pending;
      _loading = true;
      _rows = const [];
    });
    _load();
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _decide(_LocationRequest r, Future<Response<Object>> Function() call, String done) async {
    setState(() => _busy.add(r.id));
    try {
      final response = await call();
      final body = response.data;
      final message = body is Map ? body['message'] : null;
      if (!mounted) return;
      _notice(message is String && message.isNotEmpty ? message : done);
      await _load();
    } catch (error) {
      if (mounted) _notice(_message(error, 'تعذر تنفيذ الإجراء. حاول مرة أخرى.'));
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Future<void> _approve(_LocationRequest r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('الموافقة على العنوان الجديد'),
        content: Text(r.addressOnly
            ? 'عنوان «${r.storeLabel}» هيتغير إلى «${r.newAddress}».'
            : 'مكان «${r.storeLabel}» هيتنقل للنقطة الجديدة${r.newAddress.isEmpty ? '' : ' وعنوانه هيبقى «${r.newAddress}»'}، '
                'والمندوب هيستلم الطلبات من المكان الجديد.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('موافقة'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _decide(
      r,
      () => _api.post<Object>(ApiEndpoints.approveMerchantLocation(r.id), data: const <String, Object?>{}),
      'تمت الموافقة وتم تغيير مكان المحل',
    );
  }

  Future<void> _reject(_LocationRequest r) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('رفض طلب تغيير العنوان'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'سبب الرفض (هيوصل للتاجر)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerDark),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('رفض'),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    // متعملش dispose هنا: الديالوج لسه بيقفل (animation) والـ TextField لسه ماسك الكنترولر.
    if (ok != true || !mounted) return;
    if (reason.isEmpty) {
      _notice('اكتب سبب الرفض');
      return;
    }
    await _decide(
      r,
      () => _api.post<Object>(ApiEndpoints.rejectMerchantLocation(r.id), data: {'reason': reason}),
      'تم رفض الطلب',
    );
  }

  Future<void> _openMap(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      _notice('تعذر فتح الخريطة');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
        title: const Text('طلبات تغيير عنوان المحلات', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('مستنية قرار')),
              ButtonSegment(value: false, label: Text('اتقفلت')),
            ],
            selected: {_pending},
            onSelectionChanged: (s) => _switch(s.first),
          ),
        ),
        Expanded(
          child: BrandRefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                if (_loading)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                else if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(children: [
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          _load();
                        },
                        child: const Text('إعادة المحاولة'),
                      ),
                    ]),
                  )
                else if (_rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Text(
                      _pending ? 'مفيش طلبات تغيير عنوان مستنية قرار دلوقتي.\nلما أي تاجر يطلب يغيّر عنوان محله هيظهر هنا.' : 'مفيش طلبات اتقفلت لسه.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                else
                  for (final r in _rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _RequestCard(
                        request: r,
                        highlighted: r.id == widget.focusId,
                        busy: _busy.contains(r.id),
                        onApprove: () => _approve(r),
                        onReject: () => _reject(r),
                        onMap: _openMap,
                      ),
                    ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _LocationRequest {
  const _LocationRequest({
    required this.id,
    required this.number,
    required this.status,
    required this.storeName,
    required this.ownerName,
    required this.phone,
    required this.area,
    required this.oldAddress,
    required this.oldLat,
    required this.oldLng,
    required this.newAddress,
    required this.newLat,
    required this.newLng,
    required this.addressOnly,
    required this.distanceKm,
    required this.reason,
    required this.rejectReason,
    required this.decidedBy,
    required this.createdAt,
    required this.decidedAt,
    required this.canDecide,
  });

  final int id;
  final String number;
  final String status;
  final String storeName;
  final String ownerName;
  final String phone;
  final String area;
  final String oldAddress;
  final double? oldLat;
  final double? oldLng;
  final String newAddress;
  final double? newLat;
  final double? newLng;
  final bool addressOnly;
  final double? distanceKm;
  final String reason;
  final String rejectReason;
  final String decidedBy;
  final DateTime? createdAt;
  final DateTime? decidedAt;
  final bool canDecide;

  static String _t(Object? v) => v == null ? '' : '$v'.trim();
  static double? _d(Object? v) => v is num ? v.toDouble() : double.tryParse(_t(v));

  String get storeLabel => storeName.isNotEmpty ? storeName : (ownerName.isNotEmpty ? ownerName : 'المحل');

  factory _LocationRequest.fromJson(Map<dynamic, dynamic> j) {
    double? point(Object? v) {
      final d = _d(v);
      return d == null || d == 0 ? null : d;
    }

    return _LocationRequest(
      id: j['id'] is num ? (j['id'] as num).toInt() : int.tryParse(_t(j['id'])) ?? 0,
      number: _t(j['requestNumber']),
      status: _t(j['status']),
      storeName: _t(j['storeName']),
      ownerName: _t(j['ownerName']),
      phone: _t(j['phone']),
      area: _t(j['area']),
      oldAddress: _t(j['oldAddress']),
      oldLat: point(j['oldLatitude']),
      oldLng: point(j['oldLongitude']),
      newAddress: _t(j['newAddress']),
      newLat: point(j['newLatitude']),
      newLng: point(j['newLongitude']),
      addressOnly: j['addressOnly'] == true,
      distanceKm: _d(j['distanceKm']),
      reason: _t(j['reason']),
      rejectReason: _t(j['rejectReason']),
      decidedBy: _t(j['decidedBy']),
      createdAt: DateTime.tryParse(_t(j['createdAt']))?.toLocal(),
      decidedAt: DateTime.tryParse(_t(j['decidedAt']))?.toLocal(),
      canDecide: j['canDecide'] == true,
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.highlighted,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    required this.onMap,
  });

  final _LocationRequest request;
  final bool highlighted;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final void Function(double lat, double lng) onMap;

  static String _date(DateTime? d) => d == null
      ? ''
      : '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')} '
          '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Widget _line(String label, String value) => value.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$label: ', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              TextSpan(text: value, style: TextStyle(fontSize: 11.5, color: AppColors.ink)),
            ]),
          ),
        );

  Widget _place(String title, String address, double? lat, double? lng, {bool strong = false}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty) Text(title, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          Row(children: [
            Expanded(
              child: Text(
                address.isEmpty ? '—' : address,
                style: TextStyle(
                  fontSize: strong ? 13.5 : 12.5,
                  fontWeight: strong ? FontWeight.bold : FontWeight.normal,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (lat != null && lng != null)
              TextButton.icon(
                onPressed: () => onMap(lat, lng),
                icon: const Icon(Icons.map_outlined, size: 16),
                label: const Text('الخريطة', style: TextStyle(fontSize: 11)),
              ),
          ]),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final r = request;
    final pending = r.status == 'pending';
    final (statusText, statusColor, statusBg) = switch (r.status) {
      'approved' => ('اتوافق عليه', AppColors.successDark, AppColors.successLight),
      'rejected' => ('مرفوض', AppColors.dangerDark, AppColors.dangerLight),
      'cancelled' => ('التاجر لغاه', AppColors.textSecondary, AppColors.surfaceMuted),
      _ => ('مستني قرار', AppColors.warningDark, AppColors.warningLight),
    };
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: highlighted ? AppColors.primaryDark : AppColors.surfaceHighlight, width: highlighted ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
            child: Text(statusText, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
          ),
          const SizedBox(width: 6),
          if (r.addressOnly)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(20)),
              child: Text('العنوان المكتوب بس', style: TextStyle(fontSize: 10, color: AppColors.infoDark)),
            ),
          const Spacer(),
          Text(r.number, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 8),
        Text(r.storeLabel, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
        _line('صاحب المحل', r.storeName.isNotEmpty ? r.ownerName : ''),
        _line('الموبايل', r.phone),
        _line('المنطقة الحالية', r.area),
        const SizedBox(height: 10),
        _place('المكان الحالي', r.oldAddress, r.oldLat, r.oldLng),
        const SizedBox(height: 4),
        Row(children: [
          MotionIcon(Icons.arrow_downward_rounded, size: 16, color: AppColors.primaryDark),
          const SizedBox(width: 4),
          Text(
            r.distanceKm == null ? 'المكان المطلوب' : 'المكان المطلوب (على بعد ${r.distanceKm!.toStringAsFixed(1)} كم)',
            style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
          ),
        ]),
        _place('', r.newAddress, r.newLat, r.newLng, strong: true),
        _line('سبب التاجر', r.reason),
        _line('تاريخ الطلب', _date(r.createdAt)),
        if (!pending) ...[
          _line('سبب الرفض', r.rejectReason),
          _line('القرار', [r.decidedBy, _date(r.decidedAt)].where((s) => s.isNotEmpty).join(' • ')),
        ],
        if (pending && r.canDecide) ...[
          const SizedBox(height: 12),
          if (busy)
            const Center(child: Padding(padding: EdgeInsets.all(6), child: CircularProgressIndicator(strokeWidth: 2)))
          else
            Row(children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
                  onPressed: onApprove,
                  child: const Text('موافقة'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerDark),
                  onPressed: onReject,
                  child: const Text('رفض'),
                ),
              ),
            ]),
        ],
      ]),
    );
  }
}
