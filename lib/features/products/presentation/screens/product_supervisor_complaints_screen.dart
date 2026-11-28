import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/support/data/datasources/support_inbox_api_data_source.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/domain/entities/local_event.dart';
import 'package:barwah_app/features/products/data/datasources/product_escalation_store.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_head_escalation.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_complaints/product_complaints_parts.dart';

class ProductSupervisorComplaintsScreen extends StatefulWidget {
  const ProductSupervisorComplaintsScreen({super.key, this.embedded = false});

  /// Inside the "complaints" tab (no top bar of its own, and bottom spacing for
  /// the bottom bar).
  final bool embedded;

  @override
  State<ProductSupervisorComplaintsScreen> createState() =>
      _ProductSupervisorComplaintsScreenState();
}

class _ProductSupervisorComplaintsScreenState
    extends State<ProductSupervisorComplaintsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final List<ProductComplaintsProductComplaint> _complaints = [
    ProductComplaintsProductComplaint(
      id: 'C-201',
      customerId: 'buyer-C-201',
      customerAr: 'أحمد محمد',
      customerEn: 'Ahmed Mohamed',
      subjectAr: 'تأخر استلام المنتج',
      subjectEn: 'Product delivery delay',
      productAr: 'ساعة ذكية',
      productEn: 'Smart watch',
      status: ProductComplaintsComplaintStatus.newCase,
      updatedAt: DateTime.now().subtract(const Duration(minutes: 45)),
    ),
    ProductComplaintsProductComplaint(
      id: 'C-202',
      customerId: 'buyer-C-202',
      customerAr: 'سارة علي',
      customerEn: 'Sarah Ali',
      subjectAr: 'شكوى عامة عن المتجر',
      subjectEn: 'General store complaint',
      productAr: 'شكوى عامة',
      productEn: 'General complaint',
      status: ProductComplaintsComplaintStatus.inProgress,
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
  ];
  ProductComplaintsComplaintStatus? _statusFilter;
  bool _onlyWithHead = false;
  bool _onlyOverdue = false;
  Map<String, ProductEscalation> _escalations = const {};
  bool _isLoading = true;
  Object? _loadError;
  final bool _remote = AuthSession.isSignedIn;
  Timer? _remoteTimer;
  StreamSubscription<dynamic>? _remoteLive;
  late final SupportInboxApiDataSource _inbox = SupportInboxApiDataSource(
    apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'),
  );

  Future<void> _loadRemote() async {
    try {
      final tickets = await _inbox.load();
      if (!mounted) return;
      final previous = {for (final c in _complaints) c.id: c};
      setState(() {
        _complaints
          ..clear()
          ..addAll(tickets.map((t) {
            final fresh = productComplaintsFromTicket(t);
            final old = previous[fresh.id];
            // keep a local in-progress mark until the server closes it
            return old != null &&
                    old.status == ProductComplaintsComplaintStatus.inProgress &&
                    fresh.status == ProductComplaintsComplaintStatus.newCase
                ? fresh.copyWith(status: ProductComplaintsComplaintStatus.inProgress)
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

  ProductEscalation? _escalationOf(ProductComplaintsProductComplaint complaint) =>
      _escalations[ProductEscalation.keyOf(
          ProductEscalationKind.complaint, complaint.id)];

  bool _isOverdue(ProductComplaintsProductComplaint complaint) {
    final escalation = _escalationOf(complaint);
    if (escalation != null && escalation.isOverdue(DateTime.now())) return true;
    final open = complaint.status == ProductComplaintsComplaintStatus.newCase ||
        complaint.status == ProductComplaintsComplaintStatus.inProgress;
    return open &&
        escalation == null &&
        DateTime.now().difference(complaint.updatedAt) > productComplaintsSupervisorSla;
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
      final saved = prefs.getString(productComplaintsStorageKey);
      if (saved != null) {
        final decoded = jsonDecode(saved);
        if (decoded is! List) {
          throw const FormatException('Saved product complaints must be a list.');
        }
        final restored = decoded.map((value) {
          if (value is! Map<String, dynamic> || value['id'] is! String) {
            throw const FormatException('Saved product complaint is invalid.');
          }
          return ProductComplaintsProductComplaint.fromJson(value);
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
      productComplaintsStorageKey,
      jsonEncode(_complaints.map((item) => item.toJson()).toList()),
    );
    if (!saved) throw StateError('Could not save product complaints.');
  }

  List<ProductComplaintsProductComplaint> _visibleComplaints(bool isArabic) {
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
    ProductComplaintsProductComplaint complaint,
    ProductComplaintsComplaintStatus status,
    bool isArabic,
  ) async {
    final index = _complaints.indexOf(complaint);
    if (index < 0) return;
    final previous = complaint;
    final updated = complaint.copyWith(status: status, updatedAt: DateTime.now());
    setState(() => _complaints[index] = updated);
    try {
      final ticketId = int.tryParse(complaint.id);
      if (_remote &&
          ticketId != null &&
          (status == ProductComplaintsComplaintStatus.resolved ||
              status == ProductComplaintsComplaintStatus.archived)) {
        await _inbox.close(ticketId);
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
      _message(productComplaintsCopy(isArabic, 'تعذر حفظ التغيير.', 'Could not save the change.'));
      return;
    }
    try {
      await productComplaintsRecordAudit(
        updated,
        'complaint_${status.name}',
        productComplaintsStatusLabel(status, isArabic),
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
      productComplaintsCopy(isArabic, 'تم تحديث حالة الشكوى.', 'Complaint status updated.'),
    );
    }
  }

  Future<void> _sendCustomerMessage(
    ProductComplaintsProductComplaint complaint,
    bool isArabic,
  ) async {
    final controller = TextEditingController();
    try {
      final message = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(productComplaintsCopy(isArabic, 'إرسال رسالة للعميل', 'Message customer')),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: productComplaintsCopy(isArabic, 'اكتب الرسالة', 'Write a message'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(productComplaintsCopy(isArabic, 'إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isNotEmpty) Navigator.pop(dialogContext, value);
              },
              child: Text(productComplaintsCopy(isArabic, 'إرسال', 'Send')),
            ),
          ],
        ),
      );
      if (message == null || !mounted) return;
      final index = _complaints.indexOf(complaint);
      if (index < 0) return;
      final updated = complaint.copyWith(
        status: ProductComplaintsComplaintStatus.waitingCustomer,
        updatedAt: DateTime.now(),
        latestMessage: message,
      );
      setState(() => _complaints[index] = updated);
      await _save();
      await productComplaintsRecordAudit(updated, 'complaint_message_queued', message);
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
        _message(productComplaintsCopy(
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
        _message(productComplaintsCopy(
        isArabic,
        'تعذر حفظ الرسالة أو إرسال التنبيه المحلي.',
        'Could not save the message or local notice.',
      ));
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _escalate(ProductComplaintsProductComplaint complaint, bool isArabic) async {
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
              status: ProductComplaintsComplaintStatus.inProgress,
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

  void _message(String value) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: CountText(value)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final visible = _visibleComplaints(isArabic);
    final filters = <({String label, ProductComplaintsComplaintStatus? value})>[
      (label: productComplaintsCopy(isArabic, 'الكل', 'All'), value: null),
      (label: productComplaintsStatusLabel(ProductComplaintsComplaintStatus.newCase, isArabic), value: ProductComplaintsComplaintStatus.newCase),
      (label: productComplaintsStatusLabel(ProductComplaintsComplaintStatus.inProgress, isArabic), value: ProductComplaintsComplaintStatus.inProgress),
      (label: productComplaintsStatusLabel(ProductComplaintsComplaintStatus.waitingCustomer, isArabic), value: ProductComplaintsComplaintStatus.waitingCustomer),
      (label: productComplaintsStatusLabel(ProductComplaintsComplaintStatus.resolved, isArabic), value: ProductComplaintsComplaintStatus.resolved),
      (label: productComplaintsStatusLabel(ProductComplaintsComplaintStatus.archived, isArabic), value: ProductComplaintsComplaintStatus.archived),
    ];

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: widget.embedded ? Colors.transparent : AppColors.scaffold,
        appBar: widget.embedded
            ? null
            : AppBar(
                title: Text(productComplaintsCopy(isArabic, 'شكاوى العملاء', 'Customer complaints')),
              ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(productComplaintsCopy(isArabic, 'تعذر تحميل الشكاوى.', 'Could not load complaints.')),
                        const SizedBox(height: 10),
                        FilledButton(onPressed: _load, child: Text(productComplaintsCopy(isArabic, 'إعادة المحاولة', 'Retry'))),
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
                          hintText: productComplaintsCopy(isArabic, 'ابحث برقم الشكوى أو العميل أو المنتج', 'Search complaint, customer, or product'),
                          prefixIcon: const MotionIcon(Icons.search),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: productComplaintsCopy(isArabic, 'مسح البحث', 'Clear search'),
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
                            label: Text(productComplaintsCopy(isArabic, 'عند الرئيس', 'With head')),
                            selected: _onlyWithHead,
                            onSelected: (v) => setState(() => _onlyWithHead = v),
                          ),
                          FilterChip(
                            label: Text(productComplaintsCopy(isArabic, 'متأخرة', 'Overdue')),
                            selected: _onlyOverdue,
                            onSelected: (v) => setState(() => _onlyOverdue = v),
                          ),
                        ],
                      )),
                      const SizedBox(height: 12),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(30),
                          child: Text(productComplaintsCopy(isArabic, 'لا توجد شكاوى مطابقة.', 'No complaints match these filters.'), textAlign: TextAlign.center),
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
                                      Chip(label: Text(productComplaintsStatusLabel(complaint.status, isArabic)), labelStyle: TextStyle(color: productComplaintsStatusColor(complaint.status), fontSize: 11), visualDensity: VisualDensity.compact, side: BorderSide.none, backgroundColor: productComplaintsStatusColor(complaint.status).withValues(alpha: .09)),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text('${isArabic ? complaint.subjectAr : complaint.subjectEn} · ${isArabic ? complaint.productAr : complaint.productEn}'),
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
                                      productComplaintsCopy(isArabic, 'متأخرة: تجاوزت 24 ساعة دون إجراء', 'Overdue: no action for over 24h'),
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.dangerDark),
                                    ),
                                  ],
                                  if (complaint.latestMessage?.isNotEmpty == true) ...[
                                    const SizedBox(height: 6),
                                    CountText('${productComplaintsCopy(isArabic, 'آخر رسالة:', 'Latest message:')} ${complaint.latestMessage}', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                                  ],
                                  const SizedBox(height: 7),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 2,
                                    children: [
                                      if (complaint.status != ProductComplaintsComplaintStatus.archived) ...[
                                        TextButton(onPressed: () => _changeStatus(complaint, ProductComplaintsComplaintStatus.inProgress, isArabic), child: Text(productComplaintsCopy(isArabic, 'متابعة', 'Investigate'))),
                                        TextButton(onPressed: () => _changeStatus(complaint, ProductComplaintsComplaintStatus.waitingCustomer, isArabic), child: Text(productComplaintsCopy(isArabic, 'بانتظار العميل', 'Wait for customer'))),
                                        TextButton(onPressed: () => _changeStatus(complaint, ProductComplaintsComplaintStatus.resolved, isArabic), child: Text(productComplaintsCopy(isArabic, 'حل الشكوى', 'Resolve'))),
                                        TextButton(onPressed: () => _sendCustomerMessage(complaint, isArabic), child: Text(productComplaintsCopy(isArabic, 'إرسال رسالة', 'Message'))),
                                        if (_escalationOf(complaint) == null || _escalationOf(complaint)!.canEscalateAgain)
                                          TextButton(onPressed: () => _escalate(complaint, isArabic), child: Text(productComplaintsCopy(isArabic, 'تصعيد', 'Escalate'))),
                                        TextButton(onPressed: () => _changeStatus(complaint, ProductComplaintsComplaintStatus.archived, isArabic), child: Text(productComplaintsCopy(isArabic, 'أرشفة', 'Archive'))),
                                      ] else
                                        TextButton(onPressed: () => _changeStatus(complaint, ProductComplaintsComplaintStatus.newCase, isArabic), child: Text(productComplaintsCopy(isArabic, 'استعادة', 'Restore'))),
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
