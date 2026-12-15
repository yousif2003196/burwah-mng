import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// Name-change requests from the user app (customers, captains and store
/// owners): the executive manager approves the new name as sent, corrects it
/// and approves, or rejects it with a reason the person reads.
class HeadSupervisorNameChangeScreen extends StatefulWidget {
  const HeadSupervisorNameChangeScreen({super.key, this.focusId});

  /// The request a notification pointed at; it is shown first when pending.
  final int? focusId;

  @override
  State<HeadSupervisorNameChangeScreen> createState() => _HeadSupervisorNameChangeScreenState();
}

class _HeadSupervisorNameChangeScreenState extends State<HeadSupervisorNameChangeScreen> {
  ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  /// true: waiting for a decision; false: already decided.
  bool _pending = true;
  List<_NameRequest> _rows = const [];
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
        ApiEndpoints.nameChangeRequests,
        queryParameters: {'status': _pending ? 'pending' : 'done', 'pageSize': 100},
      );
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final rows = [
        if (data is List)
          for (final row in data.whereType<Map>()) _NameRequest.fromJson(row),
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
        _error = _message(error, 'تعذر تحميل طلبات تغيير الاسم من السيرفر.');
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

  Future<void> _decide(_NameRequest r, Future<Response<Object>> Function() call, String done) async {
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

  Future<void> _approve(_NameRequest r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('الموافقة على الاسم الجديد'),
        content: Text('اسم الحساب هيتغير من «${r.oldName}» إلى «${r.newName}» في كل مكان.'),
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
      () => _api.post<Object>(ApiEndpoints.approveNameChange(r.id), data: const <String, Object?>{}),
      'تمت الموافقة وتم تغيير الاسم',
    );
  }

  Future<void> _editAndApprove(_NameRequest r) async {
    final parts = [
      for (var i = 0; i < 4; i++) TextEditingController(text: i < r.nameParts.length ? r.nameParts[i] : ''),
    ];
    final english = TextEditingController(text: r.nameEn);
    const labels = ['الاسم الأول', 'الاسم الثاني', 'الاسم الثالث', 'الاسم الأخير'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تعديل الاسم قبل الموافقة'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('صحّح الاسم زي ما هو في البطاقة، وبعدين وافق.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            for (var i = 0; i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: parts[i],
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(labelText: labels[i], isDense: true),
                ),
              ),
            TextField(
              controller: english,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الاسم بالإنجليزي', isDense: true),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حفظ وموافقة'),
          ),
        ],
      ),
    );
    final data = <String, Object?>{
      'firstName': parts[0].text.trim(),
      'secondName': parts[1].text.trim(),
      'thirdName': parts[2].text.trim(),
      'lastName': parts[3].text.trim(),
      'nameEn': english.text.trim(),
    };
    // The controllers are left to the garbage collector: disposing them right after
    // the dialog closes (its exit animation still shows the fields) throws
    // "_dependents.isEmpty is not true".
    if (ok != true || !mounted) return;
    await _decide(
      r,
      () => _api.post<Object>(ApiEndpoints.approveNameChange(r.id), data: data),
      'تمت الموافقة على الاسم بعد التعديل',
    );
  }

  Future<void> _reject(_NameRequest r) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('رفض طلب تغيير الاسم'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'سبب الرفض (هيوصل لصاحب الطلب)'),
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
    if (ok != true || !mounted) return;
    if (reason.isEmpty) {
      _notice('اكتب سبب الرفض');
      return;
    }
    await _decide(
      r,
      () => _api.post<Object>(ApiEndpoints.rejectNameChange(r.id), data: {'reason': reason}),
      'تم رفض الطلب',
    );
  }

  void _showImage(String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
      ),
    );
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
        title: const Text('طلبات تغيير الاسم', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('مستنية قرار')),
              ButtonSegment(value: false, label: Text('اتاخد فيها قرار')),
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
                      _pending ? 'مفيش طلبات تغيير اسم مستنية قرار.' : 'مفيش طلبات اتاخد فيها قرار لسه.',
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
                        onEdit: () => _editAndApprove(r),
                        onReject: () => _reject(r),
                        onImage: _showImage,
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

class _NameRequest {
  const _NameRequest({
    required this.id,
    required this.number,
    required this.status,
    required this.accountType,
    required this.phone,
    required this.email,
    required this.businessName,
    required this.oldName,
    required this.oldNameEn,
    required this.newName,
    required this.nameParts,
    required this.nameEn,
    required this.reason,
    required this.rejectReason,
    required this.decidedBy,
    required this.createdAt,
    required this.decidedAt,
    required this.idImages,
  });

  final int id;
  final String number;
  final String status;
  final String accountType;
  final String phone;
  final String email;
  final String businessName;
  final String oldName;
  final String oldNameEn;
  final String newName;
  final List<String> nameParts;
  final String nameEn;
  final String reason;
  final String rejectReason;
  final String decidedBy;
  final DateTime? createdAt;
  final DateTime? decidedAt;
  final List<String> idImages;

  static String _t(Object? v) => v == null ? '' : '$v'.trim();

  factory _NameRequest.fromJson(Map<dynamic, dynamic> j) {
    final parts = j['nameParts'];
    return _NameRequest(
      id: j['id'] is num ? (j['id'] as num).toInt() : int.tryParse(_t(j['id'])) ?? 0,
      number: _t(j['requestNumber']),
      status: _t(j['status']),
      accountType: _t(j['accountType']),
      phone: _t(j['phone']),
      email: _t(j['email']),
      businessName: _t(j['businessName']),
      oldName: _t(j['oldName']),
      oldNameEn: _t(j['oldNameEn']),
      newName: _t(j['newName']),
      nameParts: parts is List ? [for (final p in parts) _t(p)] : const [],
      nameEn: _t(j['nameEn']),
      reason: _t(j['reason']),
      rejectReason: _t(j['rejectReason']),
      decidedBy: _t(j['decidedBy']),
      createdAt: DateTime.tryParse(_t(j['createdAt']))?.toLocal(),
      decidedAt: DateTime.tryParse(_t(j['decidedAt']))?.toLocal(),
      idImages: [
        for (final k in ['nationalIdImageUrl', 'nationalIdBackImageUrl'])
          if (_t(j[k]).isNotEmpty) _t(j[k]),
      ],
    );
  }

  String get accountLabel => switch (accountType) {
        'merchant' => 'تاجر',
        'delivery' => 'كابتن',
        _ => 'عميل',
      };
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.highlighted,
    required this.busy,
    required this.onApprove,
    required this.onEdit,
    required this.onReject,
    required this.onImage,
  });

  final _NameRequest request;
  final bool highlighted;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onEdit;
  final VoidCallback onReject;
  final ValueChanged<String> onImage;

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

  @override
  Widget build(BuildContext context) {
    final r = request;
    final pending = r.status == 'pending';
    final (statusText, statusColor, statusBg) = switch (r.status) {
      'approved' => ('اتوافق عليه', AppColors.successDark, AppColors.successLight),
      'rejected' => ('مرفوض', AppColors.dangerDark, AppColors.dangerLight),
      _ => ('مستني قرار', AppColors.warningDark, AppColors.warningLight),
    };
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: highlighted ? AppColors.primaryDark : AppColors.surfaceHighlight, width: highlighted ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(20)),
            child: Text(statusText, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(20)),
            child: Text(r.accountLabel, style: TextStyle(fontSize: 10, color: AppColors.infoDark)),
          ),
          const Spacer(),
          Text(r.number, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 10),
        Text('الاسم الحالي', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        Text(r.oldName.isEmpty ? '—' : r.oldName, style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
        const SizedBox(height: 6),
        Row(children: [
          MotionIcon(Icons.arrow_downward_rounded, size: 16, color: AppColors.primaryDark),
          const SizedBox(width: 4),
          Text('الاسم المطلوب', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        ]),
        Text(r.newName, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
        if (r.nameEn.isNotEmpty)
          Text(r.nameEn, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
        _line('السبب', r.reason),
        _line('المتجر', r.businessName),
        _line('الموبايل', r.phone),
        _line('الإيميل', r.email),
        _line('تاريخ الطلب', _date(r.createdAt)),
        if (!pending) ...[
          _line('سبب الرفض', r.rejectReason),
          _line('القرار', [r.decidedBy, _date(r.decidedAt)].where((s) => s.isNotEmpty).join(' • ')),
        ],
        if (r.idImages.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('البطاقة اللي على الحساب (الاسم الجديد لازم يطابقها)',
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Row(children: [
            for (final url in r.idImages)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: InkWell(
                  onTap: () => onImage(url),
                  borderRadius: BorderRadius.circular(8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(url, width: 96, height: 62, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                              width: 96,
                              height: 62,
                              color: AppColors.surfaceMuted,
                              alignment: Alignment.center,
                              child: const Icon(Icons.broken_image_outlined, size: 18),
                            )),
                  ),
                ),
              ),
          ]),
        ],
        if (pending) ...[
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
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton(onPressed: onEdit, child: const Text('تعديل وموافقة')),
              ),
              const SizedBox(width: 6),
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
