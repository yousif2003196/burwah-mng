import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/support/data/datasources/support_inbox_api_data_source.dart';
import 'package:barwah_app/features/support/presentation/widgets/ticket_attachments_strip.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/domain/entities/local_event.dart';
import 'package:barwah_app/features/products/data/datasources/product_escalation_store.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/domain/repositories/product_supervisor_audit_repository.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_head_escalation.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// صندوق الدعم بيرجع تذاكر كل الأقسام. تذاكر التجار قيمتها "merchants"
/// (مؤكدة من قسم مشرف التجار)؛ بنستبعد تذاكر الأقسام التانية المعروفة ونسيب
/// الباقي لمشرف المنتجات لحد ما نعرف قيمة category الخاصة بالمنتجات.
const _otherSectionCategories = {
  'merchants',
  'merchant',
  'services',
  'service',
  'used',
  'wasalny',
  'delivery',
};

bool isProductsSupportTicket(SupportInboxTicket ticket) =>
    !_otherSectionCategories.contains(ticket.category.trim().toLowerCase());

enum _ComplaintStatus { newCase, inProgress, waitingCustomer, resolved, archived }

class _ProductComplaint {
  final String id;
  final String customerId;
  final String customerAr;
  final String customerEn;
  final String subjectAr;
  final String subjectEn;
  final String productAr;
  final String productEn;
  final String? latestMessage;
  final DateTime updatedAt;
  final _ComplaintStatus status;

  const _ProductComplaint({
    required this.id,
    required this.customerId,
    required this.customerAr,
    required this.customerEn,
    required this.subjectAr,
    required this.subjectEn,
    required this.productAr,
    required this.productEn,
    required this.status,
    required this.updatedAt,
    this.latestMessage,
  });

  _ProductComplaint copyWith({
    _ComplaintStatus? status,
    DateTime? updatedAt,
    String? latestMessage,
  }) =>
      _ProductComplaint(
        id: id,
        customerId: customerId,
        customerAr: customerAr,
        customerEn: customerEn,
        subjectAr: subjectAr,
        subjectEn: subjectEn,
        productAr: productAr,
        productEn: productEn,
        status: status ?? this.status,
        updatedAt: updatedAt ?? this.updatedAt,
        latestMessage: latestMessage ?? this.latestMessage,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'customerId': customerId,
        'customerAr': customerAr,
        'customerEn': customerEn,
        'subjectAr': subjectAr,
        'subjectEn': subjectEn,
        'productAr': productAr,
        'productEn': productEn,
        'status': status.name,
        'updatedAt': updatedAt.toIso8601String(),
        'latestMessage': latestMessage,
      };

  factory _ProductComplaint.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String? ?? 'newCase';
    return _ProductComplaint(
      id: json['id'] as String,
      customerId: json['customerId'] as String? ?? json['id'] as String,
      customerAr: json['customerAr'] as String? ?? json['customer'] as String? ?? '',
      customerEn: json['customerEn'] as String? ?? json['customer'] as String? ?? '',
      subjectAr: json['subjectAr'] as String? ?? json['subject'] as String? ?? '',
      subjectEn: json['subjectEn'] as String? ?? json['subject'] as String? ?? '',
      productAr: json['productAr'] as String? ?? json['product'] as String? ?? '',
      productEn: json['productEn'] as String? ?? json['product'] as String? ?? '',
      status: _ComplaintStatus.values.firstWhere(
        (value) => value.name == statusName,
        orElse: () => _ComplaintStatus.newCase,
      ),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      latestMessage: json['latestMessage'] as String?,
    );
  }
}

class ProductSupervisorComplaintsScreen extends StatefulWidget {
  const ProductSupervisorComplaintsScreen({super.key, this.embedded = false});

  /// جوه تبويب "الشكاوى" (من غير شريط علوي خاص، ومسافة تحت للشريط السفلي).
  final bool embedded;

  @override
  State<ProductSupervisorComplaintsScreen> createState() =>
      _ProductSupervisorComplaintsScreenState();
}

class _ProductSupervisorComplaintsScreenState
    extends State<ProductSupervisorComplaintsScreen> {
  static const _storageKey = 'product_supervisor_complaints_v1';
  final TextEditingController _searchController = TextEditingController();
  final List<_ProductComplaint> _complaints = [
    _ProductComplaint(
      id: 'C-201',
      customerId: 'buyer-C-201',
      customerAr: 'أحمد محمد',
      customerEn: 'Ahmed Mohamed',
      subjectAr: 'تأخر استلام المنتج',
      subjectEn: 'Product delivery delay',
      productAr: 'ساعة ذكية',
      productEn: 'Smart watch',
      status: _ComplaintStatus.newCase,
      updatedAt: DateTime.now().subtract(const Duration(minutes: 45)),
    ),
    _ProductComplaint(
      id: 'C-202',
      customerId: 'buyer-C-202',
      customerAr: 'سارة علي',
      customerEn: 'Sarah Ali',
      subjectAr: 'شكوى عامة عن المتجر',
      subjectEn: 'General store complaint',
      productAr: 'شكوى عامة',
      productEn: 'General complaint',
      status: _ComplaintStatus.inProgress,
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
  ];
  _ComplaintStatus? _statusFilter;
  bool _onlyWithHead = false;
  bool _onlyOverdue = false;
  Map<String, ProductEscalation> _escalations = const {};
  bool _isLoading = true;
  Object? _loadError;
  final bool _remote = AuthSession.isSignedIn;
  Timer? _remoteTimer;
  StreamSubscription<dynamic>? _remoteLive;
  /// التذكرة الأصلية من السيرفر لكل شكوى (للموبايل والإيميل ورقم التذكرة).
  Map<String, SupportInboxTicket> _tickets = const {};

  static const _resolutionPresets = <String>[
    'تم التواصل مع العميل وحل المشكلة',
    'تم التواصل مع البائع وحل المشكلة',
    'تم توضيح السياسة للعميل',
    'الشكوى غير صحيحة بعد المراجعة',
  ];

  late final SupportInboxApiDataSource _inbox = SupportInboxApiDataSource(
    apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'),
  );

  _ProductComplaint _fromTicket(SupportInboxTicket t) => _ProductComplaint(
        id: t.id.toString(),
        customerId: t.email.isEmpty ? t.id.toString() : t.email,
        customerAr: t.name,
        customerEn: t.name,
        subjectAr: t.title,
        subjectEn: t.title,
        productAr: t.ticketNumber,
        productEn: t.ticketNumber,
        latestMessage: t.description,
        status: t.isClosed ? _ComplaintStatus.resolved : _ComplaintStatus.newCase,
        updatedAt: t.createdAt,
      );

  Future<void> _loadRemote() async {
    try {
      final tickets = (await _inbox.load())
          .where(isProductsSupportTicket)
          .toList();
      if (!mounted) return;
      final previous = {for (final c in _complaints) c.id: c};
      setState(() {
        _tickets = {for (final t in tickets) '${t.id}': t};
        _complaints
          ..clear()
          ..addAll(tickets.map((t) {
            final fresh = _fromTicket(t);
            final old = previous[fresh.id];
            // keep a local in-progress mark until the server closes it
            return old != null &&
                    old.status == _ComplaintStatus.inProgress &&
                    fresh.status == _ComplaintStatus.newCase
                ? fresh.copyWith(status: _ComplaintStatus.inProgress)
                : fresh;
          }));
        _isLoading = false;
        _loadError = null;
      });
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'product supervisor complaints (inbox)',
      ));
      if (mounted && _complaints.isEmpty) {
        setState(() {
          _isLoading = false;
          _loadError = error;
        });
      }
    }
  }

  /// Open complaints that waited more than a day without supervisor action.
  static const _supervisorSla = Duration(hours: 24);

  ProductEscalation? _escalationOf(_ProductComplaint complaint) =>
      _escalations[ProductEscalation.keyOf(
          ProductEscalationKind.complaint, complaint.id)];

  bool _isOverdue(_ProductComplaint complaint) {
    final escalation = _escalationOf(complaint);
    if (escalation != null && escalation.isOverdue(DateTime.now())) return true;
    final open = complaint.status == _ComplaintStatus.newCase ||
        complaint.status == _ComplaintStatus.inProgress;
    return open &&
        escalation == null &&
        DateTime.now().difference(complaint.updatedAt) > _supervisorSla;
  }

  @override
  void initState() {
    super.initState();
    LocalEventStore.revision.addListener(_loadEscalations);
    ProductEscalationStore.revision.addListener(_loadEscalations);
    if (_remote) {
      _complaints.clear();
      _loadRemote();
      _remoteTimer =
          Timer.periodic(const Duration(seconds: 45), (_) => _loadRemote());
      _remoteLive = RealtimeHub.instance.notifications
          .where((n) => n.type == 'support_ticket')
          .listen((_) => _loadRemote());
    } else {
      _load();
    }
    _loadEscalations();
  }

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_loadEscalations);
    ProductEscalationStore.revision.removeListener(_loadEscalations);
    _remoteTimer?.cancel();
    _remoteLive?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEscalations() async {
    try {
      final all = await ProductEscalationStore().refresh();
      if (mounted) setState(() => _escalations = all);
    } on Object catch (error) {
      debugPrint('Product escalations unavailable: $error');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);
      if (saved != null) {
        final decoded = jsonDecode(saved);
        if (decoded is! List) {
          throw const FormatException('Saved product complaints must be a list.');
        }
        final restored = decoded.map((value) {
          if (value is! Map<String, dynamic> || value['id'] is! String) {
            throw const FormatException('Saved product complaint is invalid.');
          }
          return _ProductComplaint.fromJson(value);
        }).toList();
        _complaints
          ..clear()
          ..addAll(restored);
      }
      if (mounted) {
        setState(() {
        _isLoading = false;
        _loadError = null;
      });
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'product supervisor complaints',
      ));
      if (mounted) {
        setState(() {
        _isLoading = false;
        _loadError = error;
      });
      }
    }
  }

  Future<void> _save() async {
    if (_remote) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _storageKey,
      jsonEncode(_complaints.map((item) => item.toJson()).toList()),
    );
    if (!saved) throw StateError('Could not save product complaints.');
  }

  String _copy(bool isArabic, String ar, String en) => isArabic ? ar : en;

  List<_ProductComplaint> _visibleComplaints(bool isArabic) {
    final query = _searchController.text.trim().toLowerCase();
    return _complaints.where((complaint) {
      final matchesStatus = _statusFilter == null || complaint.status == _statusFilter;
      final escalation = _escalationOf(complaint);
      if (_onlyWithHead &&
          (escalation == null ||
              escalation.status == ProductEscalationStatus.decided)) {
        return false;
      }
      if (_onlyOverdue && !_isOverdue(complaint)) return false;
      final searchable = [
        complaint.id,
        complaint.customerAr,
        complaint.customerEn,
        complaint.subjectAr,
        complaint.subjectEn,
        complaint.productAr,
        complaint.productEn,
      ].join(' ').toLowerCase();
      final matchesSearch = query.isEmpty || searchable.contains(query);
      return matchesStatus && matchesSearch;
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<void> _changeStatus(
    _ProductComplaint complaint,
    _ComplaintStatus status,
    bool isArabic,
  ) async {
    // القفل على السيرفر نهائي: بنطلب سبب الحل (بيتبعت resolution) وده تأكيد كمان.
    String? resolution;
    final closing = status == _ComplaintStatus.resolved ||
        status == _ComplaintStatus.archived;
    if (_remote && closing) {
      resolution = await _askResolution(complaint, isArabic);
      if (resolution == null || !mounted) return;
    }
    final index = _complaints.indexOf(complaint);
    if (index < 0) return;
    final previous = complaint;
    final updated = complaint.copyWith(status: status, updatedAt: DateTime.now());
    setState(() => _complaints[index] = updated);
    try {
      final ticketId = int.tryParse(complaint.id);
      if (_remote &&
          ticketId != null &&
          (status == _ComplaintStatus.resolved ||
              status == _ComplaintStatus.archived)) {
        await _inbox.close(ticketId, resolution: resolution);
      }
      await _save();
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'product complaint status persistence',
      ));
      if (!mounted) return;
      setState(() => _complaints[index] = previous);
      _message(_copy(isArabic, 'تعذر حفظ التغيير.', 'Could not save the change.'));
      return;
    }
    try {
      await _recordAudit(
        updated,
        'complaint_${status.name}',
        _statusLabel(status, isArabic),
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'product complaint audit recording',
      ));
    }
    if (mounted) {
      _message(
      _copy(isArabic, 'تم تحديث حالة الشكوى.', 'Complaint status updated.'),
    );
    }
  }

  Future<String?> _askResolution(
    _ProductComplaint complaint,
    bool isArabic,
  ) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(_copy(isArabic, 'قفل الشكوى', 'Close complaint')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _copy(
                    isArabic,
                    'التذكرة هتتقفل نهائيًا. اكتب باختصار اتعمل إيه:',
                    'The ticket will be closed for good. What was done?',
                  ),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 10),
                if (isArabic)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in _resolutionPresets)
                        ActionChip(
                          label: Text(p, style: const TextStyle(fontSize: 12)),
                          onPressed: () => setLocal(() => ctrl.text = p),
                        ),
                    ],
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrl,
                  maxLines: 3,
                  onChanged: (_) => setLocal(() {}),
                  decoration: InputDecoration(
                    hintText: _copy(isArabic, 'ملاحظة الحل', 'Resolution note'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_copy(isArabic, 'إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: ctrl.text.trim().length < 3
                  ? null
                  : () => Navigator.pop(ctx, ctrl.text.trim()),
              child: Text(_copy(isArabic, 'قفل التذكرة', 'Close ticket')),
            ),
          ],
        ),
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 600), ctrl.dispose);
    return result;
  }

  /// موبايل مصري 01xxxxxxxxx → 201xxxxxxxxx لواتساب.
  static String _waNumber(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) return '2$digits';
    return digits;
  }

  Future<void> _launch(Uri uri, bool isArabic) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        _message(_copy(isArabic, 'مفيش تطبيق يفتح ده على الجهاز.', 'No app can open this.'));
      }
    } on Object {
      if (mounted) {
        _message(_copy(isArabic, 'مفيش تطبيق يفتح ده على الجهاز.', 'No app can open this.'));
      }
    }
  }

  Widget _contactRow(_ProductComplaint complaint, bool isArabic) {
    final ticket = _tickets[complaint.id];
    if (ticket == null) return const SizedBox.shrink();
    final phone = ticket.phoneNumber.trim();
    final email = ticket.email.trim();
    if (phone.isEmpty && email.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (phone.isNotEmpty) ...[
            SelectableText(phone,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ActionChip(
              avatar: const Icon(Icons.call_outlined, size: 16),
              label: Text(_copy(isArabic, 'اتصال', 'Call')),
              onPressed: () => _launch(Uri(scheme: 'tel', path: phone), isArabic),
            ),
            ActionChip(
              avatar: const Icon(Icons.chat_outlined, size: 16),
              label: const Text('WhatsApp'),
              onPressed: () => _launch(
                  Uri.parse('https://wa.me/${_waNumber(phone)}'), isArabic),
            ),
          ],
          if (email.isNotEmpty)
            ActionChip(
              avatar: const Icon(Icons.email_outlined, size: 16),
              label: Text(_copy(isArabic, 'إيميل', 'Email')),
              onPressed: () => _launch(
                Uri(
                  scheme: 'mailto',
                  path: email,
                  queryParameters: {
                    'subject': '${_copy(isArabic, 'بخصوص شكواك', 'About your complaint')} ${ticket.ticketNumber.isEmpty ? '#${ticket.id}' : ticket.ticketNumber}',
                  },
                ),
                isArabic,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _sendCustomerMessage(
    _ProductComplaint complaint,
    bool isArabic,
  ) async {
    final controller = TextEditingController();
    try {
      final message = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(_copy(isArabic, 'الرد على العميل', 'Reply to customer')),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: _copy(isArabic, 'اكتب الرد، هيوصل للعميل كإشعار', 'Write a reply; the customer gets it as a notification'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_copy(isArabic, 'إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.length >= 2) Navigator.pop(dialogContext, value);
              },
              child: Text(_copy(isArabic, 'إرسال', 'Send')),
            ),
          ],
        ),
      );
      if (message == null || !mounted) return;
      final ticketId = int.tryParse(complaint.id);
      if (_remote && ticketId != null) {
        // رد حقيقي: السيرفر بيبعته للعميل كإشعار على تطبيقه.
        try {
          final serverMessage = await _inbox.reply(ticketId, message);
          if (!mounted) return;
          final index = _complaints.indexOf(complaint);
          if (index >= 0) {
            setState(() => _complaints[index] = complaint.copyWith(
                  status: _ComplaintStatus.inProgress,
                  updatedAt: DateTime.now(),
                ));
          }
          _message(serverMessage);
          try {
            await _recordAudit(complaint, 'complaint_replied', message);
          } on Object catch (_) {}
        } on StateError catch (error) {
          if (mounted) _message(error.message);
        }
        return;
      }
      final index = _complaints.indexOf(complaint);
      if (index < 0) return;
      final updated = complaint.copyWith(
        status: _ComplaintStatus.waitingCustomer,
        updatedAt: DateTime.now(),
        latestMessage: message,
      );
      setState(() => _complaints[index] = updated);
      await _save();
      await _recordAudit(updated, 'complaint_message_queued', message);
      await LocalEventStore().publish(
        LocalEvent(
          id: 'product-complaint-message-${complaint.id}-${updated.updatedAt.microsecondsSinceEpoch}',
          recipient: complaint.customerId,
          source: 'products',
          titleAr: 'رسالة بخصوص شكواك',
          titleEn: 'Message about your complaint',
          messageAr: '${complaint.id}: $message',
          messageEn: '${complaint.id}: $message',
          createdAt: updated.updatedAt,
        ),
      );
      if (mounted) {
        _message(_copy(
        isArabic,
        'حُفظت الرسالة في صندوق التنبيهات المحلي.',
        'Message saved to the local notification inbox.',
      ));
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'product complaint customer message',
      ));
      if (mounted) {
        _message(_copy(
        isArabic,
        'تعذر حفظ الرسالة أو إرسال التنبيه المحلي.',
        'Could not save the message or local notice.',
      ));
      }
    } finally {
    }
  }

  Future<void> _escalate(_ProductComplaint complaint, bool isArabic) async {
    final sent = await escalateProductItemToHead(
      context,
      kind: ProductEscalationKind.complaint,
      refId: complaint.id,
      title: isArabic ? complaint.subjectAr : complaint.subjectEn,
      subject:
          '${isArabic ? 'العميل' : 'Customer'}: ${isArabic ? complaint.customerAr : complaint.customerEn}',
      isArabic: isArabic,
    );
    if (sent && mounted) {
      final index = _complaints.indexOf(complaint);
      if (index >= 0) {
        setState(() => _complaints[index] = complaint.copyWith(
              status: _ComplaintStatus.inProgress,
              updatedAt: DateTime.now(),
            ));
        try {
          await _save();
        } on Object catch (error, stackTrace) {
          FlutterError.reportError(FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'product complaint escalation persistence',
          ));
        }
      }
      await _loadEscalations();
    }
  }

  Future<void> _recordAudit(
    _ProductComplaint complaint,
    String actionKey,
    String details,
  ) => sl<ProductSupervisorAuditRepository>().recordEntry(
        ProductSupervisorAuditEntry(
          id: 'complaint-${complaint.id}-${DateTime.now().microsecondsSinceEpoch}',
          actionKey: actionKey,
          subject: complaint.id,
          details: '${complaint.customerAr}: $details',
          occurredAt: DateTime.now(),
        ),
      );

  void _message(String value) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: CountText(value)));
  }

  String _statusLabel(_ComplaintStatus status, bool isArabic) => switch (status) {
        _ComplaintStatus.newCase => _copy(isArabic, 'جديدة', 'New'),
        _ComplaintStatus.inProgress => _copy(isArabic, 'قيد المتابعة', 'In progress'),
        _ComplaintStatus.waitingCustomer => _copy(isArabic, 'بانتظار العميل', 'Waiting for customer'),
        _ComplaintStatus.resolved => _copy(isArabic, 'تم الحل', 'Resolved'),
        _ComplaintStatus.archived => _copy(isArabic, 'الأرشيف', 'Archived'),
      };

  Color _statusColor(_ComplaintStatus status) => switch (status) {
        _ComplaintStatus.newCase => AppColors.infoDark,
        _ComplaintStatus.inProgress => AppColors.warningDark,
        _ComplaintStatus.waitingCustomer => AppColors.info,
        _ComplaintStatus.resolved || _ComplaintStatus.archived => AppColors.successDark,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final visible = _visibleComplaints(isArabic);
    final filters = <({String label, _ComplaintStatus? value})>[
      (label: _copy(isArabic, 'الكل', 'All'), value: null),
      (label: _statusLabel(_ComplaintStatus.newCase, isArabic), value: _ComplaintStatus.newCase),
      (label: _statusLabel(_ComplaintStatus.inProgress, isArabic), value: _ComplaintStatus.inProgress),
      if (!_remote)
        (label: _statusLabel(_ComplaintStatus.waitingCustomer, isArabic), value: _ComplaintStatus.waitingCustomer),
      (label: _statusLabel(_ComplaintStatus.resolved, isArabic), value: _ComplaintStatus.resolved),
      if (!_remote)
        (label: _statusLabel(_ComplaintStatus.archived, isArabic), value: _ComplaintStatus.archived),
    ];

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: widget.embedded ? Colors.transparent : AppColors.scaffold,
        appBar: widget.embedded
            ? null
            : AppBar(
                title: Text(_copy(isArabic, 'شكاوى العملاء', 'Customer complaints')),
              ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_copy(isArabic, 'تعذر تحميل الشكاوى.', 'Could not load complaints.')),
                        const SizedBox(height: 10),
                        FilledButton(onPressed: _load, child: Text(_copy(isArabic, 'إعادة المحاولة', 'Retry'))),
                      ],
                    ),
                  )
                : BrandRefreshIndicator(
                  onRefresh: _loadRemote,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16, 16, 16, widget.embedded ? 120 : 16),
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: _copy(isArabic, 'ابحث برقم الشكوى أو العميل أو المنتج', 'Search complaint, customer, or product'),
                          prefixIcon: const MotionIcon(Icons.search),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: _copy(isArabic, 'مسح البحث', 'Clear search'),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const MotionIcon(Icons.close),
                                ),
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final filter in filters)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 7),
                                child: ChoiceChip(
                                  label: Text('${filter.label} (${_complaints.where((item) => filter.value == null || item.status == filter.value).length})'),
                                  selected: _statusFilter == filter.value,
                                  onSelected: (_) => setState(() => _statusFilter = filter.value),
                                  selectedColor: AppColors.primaryDark,
                                  labelStyle: TextStyle(color: _statusFilter == filter.value ? Colors.white : AppColors.textSecondary),
                                  backgroundColor: AppColors.surface,
                                  side: BorderSide(color: AppColors.cardBorder),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      ScrollFx(child: Wrap(
                        spacing: 7,
                        children: [
                          FilterChip(
                            label: Text(_copy(isArabic, 'عند الرئيس', 'With head')),
                            selected: _onlyWithHead,
                            onSelected: (v) => setState(() => _onlyWithHead = v),
                          ),
                          FilterChip(
                            label: Text(_copy(isArabic, 'متأخرة', 'Overdue')),
                            selected: _onlyOverdue,
                            onSelected: (v) => setState(() => _onlyOverdue = v),
                          ),
                        ],
                      )),
                      const SizedBox(height: 12),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(30),
                          child: Text(_copy(isArabic, 'لا توجد شكاوى مطابقة.', 'No complaints match these filters.'), textAlign: TextAlign.center),
                        )
                      else
                        for (final complaint in visible) ...[
                          Card(
                            color: AppColors.surface,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: Text('${complaint.id} · ${isArabic ? complaint.customerAr : complaint.customerEn}', style: const TextStyle(fontWeight: FontWeight.bold))),
                                      Chip(label: Text(_statusLabel(complaint.status, isArabic)), labelStyle: TextStyle(color: _statusColor(complaint.status), fontSize: 11), visualDensity: VisualDensity.compact, side: BorderSide.none, backgroundColor: _statusColor(complaint.status).withValues(alpha: .09)),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  // productAr في الشكاوى الحقيقية = رقم التذكرة، مش اسم منتج.
                                  Text(isArabic ? complaint.subjectAr : complaint.subjectEn,
                                      style: const TextStyle(fontWeight: FontWeight.w600)),
                                  if ((isArabic ? complaint.productAr : complaint.productEn).isNotEmpty)
                                    Text(
                                      _remote
                                          ? '${_copy(isArabic, 'تذكرة', 'Ticket')} ${complaint.productAr}'
                                          : (isArabic ? complaint.productAr : complaint.productEn),
                                      style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                                    ),
                                  _contactRow(complaint, isArabic),
                                  if (_escalationOf(complaint) != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      _escalationOf(complaint)!.status.labelAr,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: _isOverdue(complaint)
                                            ? AppColors.dangerDark
                                            : AppColors.warningDark,
                                      ),
                                    ),
                                  ] else if (_isOverdue(complaint)) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      _copy(isArabic, 'متأخرة: تجاوزت 24 ساعة دون إجراء', 'Overdue: no action for over 24h'),
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.dangerDark),
                                    ),
                                  ],
                                  if (complaint.latestMessage?.isNotEmpty == true) ...[
                                    const SizedBox(height: 6),
                                    CountText('${_remote && complaint.status != _ComplaintStatus.waitingCustomer ? _copy(isArabic, 'الشكوى:', 'Complaint:') : _copy(isArabic, 'آخر رسالة:', 'Latest message:')} ${complaint.latestMessage}', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                                  ],
                                  if (_tickets[complaint.id] case final ticket? when ticket.orderNumber.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text('${_copy(isArabic, 'على الطلب', 'Order')} ${ticket.orderNumber}', style: TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.w700)),
                                  ],
                                  if (_tickets[complaint.id] case final ticket? when ticket.attachments.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    TicketAttachmentsStrip(urls: ticket.attachments, size: 56),
                                  ],
                                  const SizedBox(height: 7),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 2,
                                    children: [
                                      // على السيرفر التذكرة يا مفتوحة يا مقفولة: المقفولة مفيش عليها إجراء.
                                      if (_remote && complaint.status == _ComplaintStatus.resolved)
                                        const SizedBox.shrink()
                                      else if (complaint.status != _ComplaintStatus.archived) ...[
                                        if (!_remote) ...[
                                          TextButton(onPressed: () => _changeStatus(complaint, _ComplaintStatus.inProgress, isArabic), child: Text(_copy(isArabic, 'متابعة', 'Investigate'))),
                                          TextButton(onPressed: () => _changeStatus(complaint, _ComplaintStatus.waitingCustomer, isArabic), child: Text(_copy(isArabic, 'بانتظار العميل', 'Wait for customer'))),
                                        ],
                                        TextButton(onPressed: () => _changeStatus(complaint, _ComplaintStatus.resolved, isArabic), child: Text(_copy(isArabic, 'حل الشكوى', 'Resolve'))),
                                        TextButton(onPressed: () => _sendCustomerMessage(complaint, isArabic), child: Text(_copy(isArabic, 'رد على العميل', 'Reply'))),
                                        if ((_escalationOf(complaint) == null || _escalationOf(complaint)!.canEscalateAgain) && context.can(Permission.escalate))
                                          TextButton(onPressed: () => _escalate(complaint, isArabic), child: Text(_copy(isArabic, 'تصعيد', 'Escalate'))),
                                        if (!_remote)
                                          TextButton(onPressed: () => _changeStatus(complaint, _ComplaintStatus.archived, isArabic), child: Text(_copy(isArabic, 'أرشفة', 'Archive'))),
                                      ] else
                                        TextButton(onPressed: () => _changeStatus(complaint, _ComplaintStatus.newCase, isArabic), child: Text(_copy(isArabic, 'استعادة', 'Restore'))),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 9),
                        ],
                    ],
                  )),
      ),
    );
  }
}
