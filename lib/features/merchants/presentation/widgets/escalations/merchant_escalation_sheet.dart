import 'package:flutter/material.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// An escalation to the executive manager: new, linked to a customer
/// complaint, or a reply to a returned escalation.
class MerchantEscalationSheet extends StatefulWidget {
  const MerchantEscalationSheet({
    super.key,
    this.followUpOf,
    this.ticket,
    this.merchantId,
    this.merchantName,
    this.productId,
    this.withdrawalId,
    this.initialKind,
    this.initialTitle,
    this.initialReason,
  });

  /// اسم التاجر المختار (علشان يظهر حتى لو مش في أول 100 تاجر في القائمة).
  final String? merchantName;

  /// منتج أو طلب سحب التصعيد عنه (بيتحط في المرجع).
  final int? productId;
  final int? withdrawalId;

  /// نوع وعنوان وتفاصيل مبدئية (المشرف يقدر يعدّلها).
  final String? initialKind;
  final String? initialTitle;
  final String? initialReason;

  /// An escalation the head returned and the supervisor is replying to (same
  /// reference and type).
  final SupervisorEscalationRecord? followUpOf;

  /// The customer complaint being escalated (the reference carries the ticket
  /// number).
  final MerchantEscalationTicket? ticket;

  /// The initially selected merchant.
  final int? merchantId;

  /// Returns true when the escalation was sent.
  static Future<bool?> show(
    BuildContext context, {
    SupervisorEscalationRecord? followUpOf,
    MerchantEscalationTicket? ticket,
    int? merchantId,
    String? merchantName,
    int? productId,
    int? withdrawalId,
    String? initialKind,
    String? initialTitle,
    String? initialReason,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => MerchantEscalationSheet(
        followUpOf: followUpOf,
        ticket: ticket,
        merchantId: merchantId,
        merchantName: merchantName,
        productId: productId,
        withdrawalId: withdrawalId,
        initialKind: initialKind,
        initialTitle: initialTitle,
        initialReason: initialReason,
      ),
    );
  }

  @override
  State<MerchantEscalationSheet> createState() => _MerchantEscalationSheetState();
}

/// Data of the complaint the escalation will be linked to.
class MerchantEscalationTicket {
  const MerchantEscalationTicket({
    required this.id,
    required this.title,
    required this.description,
    required this.customerName,
  });

  final int id;
  final String title;
  final String description;
  final String customerName;
}

class _MerchantEscalationSheetState extends State<MerchantEscalationSheet> {
  /// أنواع التصعيد: حاجات برا صلاحيات مشرف التجار، أو خطرها أكبر من قراره لوحده.
  static const _kinds = <(String, String)>[
    ('complaint', 'شكوى عميل'),
    ('repeated', 'شكاوى متكررة / تاجر مش متعاون'),
    ('violation', 'مخالفة تاجر'),
    ('fraud', 'شبهة نصب أو تلاعب'),
    ('ban', 'إيقاف نهائي أو قانوني'),
    ('unblock', 'طلب رفع إيقاف'),
    ('product', 'منتج ممنوع أو خطر'),
    ('withdrawal', 'طلب سحب مشكوك فيه'),
    ('payment', 'نزاع فلوس / تعويض'),
    ('commission', 'تعديل عمولة تاجر'),
    ('assignment', 'نقل أو ربط تاجر'),
    ('permission', 'صلاحياتي'),
    ('technical', 'مشكلة تقنية'),
    ('other', 'أخرى'),
  ];

  late String _kind;
  final _title = TextEditingController();
  final _reason = TextEditingController();
  List<Map<String, dynamic>> _merchants = const [];
  int? _merchantId;
  bool _sending = false;
  String? _error;

  SupervisorEscalationRecord? get _followUp => widget.followUpOf;
  bool get _isFollowUp => _followUp != null;

  @override
  void initState() {
    super.initState();
    final followUp = _followUp;
    final ticket = widget.ticket;
    _kind = followUp?.kind ?? widget.initialKind ?? 'complaint';
    _merchantId = followUp?.merchantId ?? widget.merchantId;
    // التاجر المختار يظهر في القائمة حتى قبل ما تتحمّل (أو لو مش في أول 100).
    if (_merchantId != null && widget.merchantName != null) {
      _merchants = [
        {'id': _merchantId, 'storeName': widget.merchantName},
      ];
    }
    if (widget.initialTitle != null) _title.text = widget.initialTitle!;
    if (widget.initialReason != null) _reason.text = widget.initialReason!;
    if (ticket != null) {
      _title.text = ticket.title;
      _reason.text = ticket.customerName.isEmpty
          ? ''
          : 'شكوى من ${ticket.customerName}: ${ticket.description}\n\n';
    }
    if (!_isFollowUp) {
      MerchantsApi.merchants(pageSize: 100).then((rows) {
        if (!mounted) return;
        final selected = _merchant;
        setState(() => _merchants = [
              ...rows,
              if (selected != null &&
                  !rows.any((m) => (m['id'] as num?)?.toInt() == _merchantId))
                selected,
            ]);
      }).catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _reason.dispose();
    super.dispose();
  }

  String _merchantName(Map<String, dynamic> m) => '${m['storeName'] ?? m['ownerName'] ?? ''}'.trim();

  String _kindLabel(String kind) =>
      _kinds.where((k) => k.$1 == kind).map((k) => k.$2).firstOrNull ?? kind;

  Map<String, dynamic>? get _merchant =>
      _merchants.where((m) => (m['id'] as num?)?.toInt() == _merchantId).firstOrNull;

  Future<void> _send() async {
    final followUp = _followUp;
    final title = _title.text.trim();
    final reason = _reason.text.trim();
    if ((followUp == null && title.isEmpty) || reason.length < 5) {
      setState(() => _error = followUp == null
          ? 'اكتب العنوان والسبب (السبب 5 حروف على الأقل)'
          : 'اكتب ردك على توجيه الرئيس (5 حروف على الأقل)');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final merchant = _merchant;
    final String refKey;
    final String fullTitle;
    final String fullReason;
    if (followUp != null) {
      refKey = followUp.refKey;
      fullTitle = 'متابعة #${followUp.id}: ${followUp.title}';
      fullReason = 'رد المشرف: $reason'
          '${followUp.decisionNote.isEmpty ? '' : '\nتوجيه الرئيس: ${followUp.decisionNote}'}';
    } else {
      refKey = SupervisorEscalationRecord.buildRefKey(
        merchantId: _merchantId,
        ticketId: widget.ticket?.id,
        productId: widget.productId,
        withdrawalId: widget.withdrawalId,
      );
      fullTitle = '${_kindLabel(_kind)}: $title'
          '${merchant == null ? '' : ' — التاجر: ${_merchantName(merchant)}'}';
      fullReason = reason;
    }
    try {
      await sl<SupervisorEscalationsApi>().create(
        kind: _kind,
        refKey: refKey,
        title: fullTitle,
        reason: fullReason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(followUp == null
              ? 'اتصعّد ل${SupervisorScope.targetAr} ووصله إشعار'
              : 'ردك وصل ل${SupervisorScope.targetAr}')));
      Navigator.of(context).pop(true);
    } on SupervisorEscalationRejection catch (e) {
      if (mounted) {
        setState(() {
        _sending = false;
        _error = e.message;
      });
      }
    } on Object {
      if (mounted) {
        setState(() {
        _sending = false;
        _error = 'تعذر إرسال التصعيد، حاول تاني';
      });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final followUp = _followUp;
    final ticket = widget.ticket;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                  followUp != null
                      ? 'الرد على توجيه المدير التنفيذي'
                      : ticket != null
                          ? 'تصعيد شكوى #TCK-${ticket.id} للمدير التنفيذي'
                          : 'تصعيد جديد للمدير التنفيذي',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 12),
              if (followUp != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    '${followUp.title}\n'
                    'توجيه الرئيس: ${followUp.decisionNote.isEmpty ? followUp.statusText : followUp.decisionNote}',
                    style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.warningDark, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final k in _kinds)
                      ChoiceChip(
                        label: Text(k.$2),
                        selected: _kind == k.$1,
                        onSelected: (_) => setState(() => _kind = k.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  key: ValueKey('merchant-${_merchants.length}'),
                  initialValue: _merchant == null ? null : _merchantId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'التاجر (اختياري)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('بدون تاجر محدد')),
                    for (final m in _merchants)
                      DropdownMenuItem<int?>(
                        value: (m['id'] as num?)?.toInt(),
                        child: Text(_merchantName(m), overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (id) => setState(() => _merchantId = id),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: 'العنوان',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
              TextField(
                controller: _reason,
                minLines: 3,
                maxLines: 6,
                maxLength: 900,
                decoration: InputDecoration(
                  labelText: followUp != null ? 'ردك واللي اتعمل' : 'السبب والتفاصيل',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, style: TextStyle(color: AppColors.dangerDark, fontSize: 12)),
                ),
              FilledButton.icon(
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_outlined),
                label: Text(followUp != null ? 'إرسال الرد للرئيس' : 'إرسال للمدير التنفيذي'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
