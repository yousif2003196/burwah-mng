import 'dart:async';
import 'dart:convert';

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/support/data/datasources/support_inbox_api_data_source.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_head_escalation.dart' show askProductEscalationReason;
import 'package:barwah_app/features/services_supervisor/data/datasources/services_activity_log.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_escalation_store.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_complaints/services_complaints_complaint_card.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_complaints/services_complaints_parts.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_complaints/services_complaints_service_complaint_details_sheet.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_complaints/services_complaints_services_complaint_escalation_sheet.dart';

class ServicesComplaintsScreen extends StatefulWidget {
  const ServicesComplaintsScreen({super.key});

  @override
  State<ServicesComplaintsScreen> createState() =>
      _ServicesComplaintsScreenState();
}

class _ServicesComplaintsScreenState extends State<ServicesComplaintsScreen> {
  final _searchController = TextEditingController();
  int _selectedFilter = 0;
  Map<String, dynamic> _savedActions = const {};
  bool _isLoadingActions = true;
  Map<String, ServicesEscalation> _escalations = const {};
  Map<String, DateTime> _firstSeen = const {};
  final _escalationStore = ServicesEscalationStore();

  ServicesEscalation? _escalationOf(ServicesComplaintsServiceComplaint c) =>
      _escalations[ServicesEscalation.keyOf(ServicesEscalationKind.complaint, c.id)];

  /// 24h without action for open cases, 48h once with the head.
  bool _isOverdue(ServicesComplaintsServiceComplaint c) {
    final escalation = _escalationOf(c);
    final now = DateTime.now();
    if (escalation != null) return escalation.isOverdue(now);
    if (c.status == ServicesComplaintsComplaintStatus.closed ||
        c.status == ServicesComplaintsComplaintStatus.waiting) {
      return false;
    }
    final seen = c.createdAt ?? _firstSeen[c.id];
    return seen != null && now.difference(seen) > const Duration(hours: 24);
  }

  Future<void> _loadEscalations() async {
    try {
      final escalations = await _escalationStore.refresh();
      // Real account: the deadline is from the complaint's server date, not
      // from when it first appeared on the device.
      final firstSeen = _remote
          ? const <String, DateTime>{}
          : await _escalationStore.firstSeen(_complaints.map((c) => c.id));
      if (!mounted) return;
      setState(() {
        _escalations = escalations;
        _firstSeen = firstSeen;
      });
    } on Object catch (error) {
      debugPrint('Services escalations unavailable: $error');
    }
  }

  late final List<ServicesComplaintsServiceComplaint> _complaints = _createComplaints();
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
      final waiting = {
        for (final c in _complaints)
          if (c.status == ServicesComplaintsComplaintStatus.waiting) c.id
      };
      setState(() {
        _complaints
          ..clear()
          ..addAll(tickets.map((t) => ServicesComplaintsServiceComplaint(
                id: t.id.toString(),
                status: t.isClosed
                    ? ServicesComplaintsComplaintStatus.closed
                    : (waiting.contains(t.id.toString())
                        ? ServicesComplaintsComplaintStatus.waiting
                        : ServicesComplaintsComplaintStatus.investigating),
                priority: t.serviceRequestNumber.isEmpty
                    ? t.ticketNumber
                    : '${t.ticketNumber} • ${t.serviceRequestNumber}',
                age: servicesComplaintsAgeOf(t.createdAt),
                client: t.name,
                provider: t.providerName.isEmpty ? '—' : t.providerName,
                service: t.title,
                description: t.description,
                location: t.email,
                price: t.price == null ? '—' : '${t.price!.round()} ج.م',
                clientPhone: t.phoneNumber,
                providerPhone: '',
                photoUrls: const [],
                action: '',
              )..createdAt = t.createdAt));
        _isLoadingActions = false;
      });
      await _loadEscalations();
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services complaints (inbox)',
      ));
      if (mounted) setState(() => _isLoadingActions = false);
    }
  }

  Future<bool> _closeAndPersist(
      ServicesComplaintsServiceComplaint complaint, AppLocalizations l10n) async {
    final ticketId = int.tryParse(complaint.id);
    if (_remote && ticketId != null) {
      try {
        await _inbox.close(ticketId);
      } on Object catch (error, stackTrace) {
        FlutterError.reportError(FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'services complaints close',
        ));
        _showMessage('تعذر إغلاق الشكوى، حاول مرة أخرى.');
        return false;
      }
    }
    return _persistComplaintActions(l10n);
  }

  @override
  void initState() {
    super.initState();
    if (_remote) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadRemote());
      _remoteTimer =
          Timer.periodic(const Duration(seconds: 45), (_) => _loadRemote());
      _remoteLive = RealtimeHub.instance.notifications
          .where((n) => n.type == 'support_ticket')
          .listen((_) => _loadRemote());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadSavedActions());
    }
    LocalEventStore.revision.addListener(_loadEscalations);
    ServicesEscalationStore.revision.addListener(_loadEscalations);
  }

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_loadEscalations);
    ServicesEscalationStore.revision.removeListener(_loadEscalations);
    _remoteTimer?.cancel();
    _remoteLive?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedActions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = prefs.getString(servicesComplaintsStorageKey);
      if (encoded != null) {
        _savedActions = jsonDecode(encoded) as Map<String, dynamic>;
        for (final complaint in _complaints) {
          final saved = _savedActions[complaint.id];
          if (saved is! Map<String, dynamic>) continue;
          complaint.status = ServicesComplaintsComplaintStatus.values.byName(
            saved['status'] as String? ?? complaint.status.name,
          );
          complaint.escalated = saved['escalated'] as bool? ?? false;
          complaint.action = saved['action'] as String? ?? complaint.action;
        }
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services complaints',
        context: ErrorDescription('while loading complaint actions'),
      ));
    } finally {
      if (mounted) setState(() => _isLoadingActions = false);
      await _loadEscalations();
    }
  }

  Future<void> _saveComplaintActions() async {
    if (_remote) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      servicesComplaintsStorageKey,
      jsonEncode({
        for (final complaint in _complaints)
          complaint.id: {
            'status': complaint.status.name,
            'escalated': complaint.escalated,
            'action': complaint.action,
          },
      }),
    );
    if (!saved) throw StateError('Could not save complaint actions.');
  }

  List<ServicesComplaintsServiceComplaint> _createComplaints() {
    if (AuthSession.isSignedIn) return <ServicesComplaintsServiceComplaint>[];
    final l10n = AppLocalizations.of(context)!;
    return [
      ServicesComplaintsServiceComplaint(
        id: 'CMP-3091',
        status: ServicesComplaintsComplaintStatus.investigating,
        priority: l10n.servicesComplaintUrgent,
        age: l10n.servicesComplaintAgeMinutes(45),
        client: l10n.servicesComplaintClientOne,
        provider: l10n.servicesComplaintProviderOne,
        service: l10n.servicesComplaintSubjectOne,
        description: l10n.servicesComplaintDescriptionOne,
        location: l10n.servicesComplaintLocationOne,
        price: l10n.servicesComplaintPriceOne,
        clientPhone: '+966500003091',
        providerPhone: '+966500003191',
        photoUrls: const [],
        action: l10n.servicesComplaintContactParties,
      ),
      ServicesComplaintsServiceComplaint(
        id: 'CMP-3038',
        status: ServicesComplaintsComplaintStatus.waiting,
        priority: l10n.servicesComplaintPriorityMedium,
        age: l10n.servicesComplaintAgeHours(2),
        client: l10n.servicesComplaintClientTwo,
        provider: l10n.servicesComplaintProviderTwo,
        service: l10n.servicesComplaintSubjectTwo,
        description: l10n.servicesComplaintDescriptionTwo,
        location: l10n.servicesComplaintLocationTwo,
        price: l10n.servicesComplaintPriceTwo,
        clientPhone: '+966500003038',
        providerPhone: '+966500003138',
        photoUrls: const [],
        action: l10n.servicesComplaintReassign,
      ),
      ServicesComplaintsServiceComplaint(
        id: 'CMP-3012',
        status: ServicesComplaintsComplaintStatus.closed,
        priority: l10n.servicesComplaintClosed,
        age: l10n.servicesComplaintClosedToday,
        client: l10n.servicesComplaintClientThree,
        provider: l10n.servicesComplaintProviderThree,
        service: l10n.servicesComplaintSubjectThree,
        description: l10n.servicesComplaintDescriptionThree,
        location: l10n.servicesComplaintLocationThree,
        price: l10n.servicesComplaintPriceThree,
        clientPhone: '+966500003012',
        providerPhone: '+966500003112',
        photoUrls: const [],
        action: l10n.servicesComplaintShowResolution,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final complaints = _filteredComplaints();

    if (_isLoadingActions) {
      return const Center(child: CircularProgressIndicator());
    }
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: BrandRefreshIndicator(
        onRefresh: _loadRemote,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
        children: [
          Text(
            l10n.servicesComplaintsTitle,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.servicesComplaintsSubtitle,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 14),
          ScrollFx(child: ServicesComplaintsMetrics(l10n: l10n, complaints: _complaints)),
          const SizedBox(height: 12),
          ScrollFx(child: _buildSearch(l10n)),
          const SizedBox(height: 8),
          ScrollFx(child: _buildFilters(l10n)),
          const SizedBox(height: 10),
          if (complaints.isEmpty)
            servicesComplaintsEmptyState(l10n)
          else
            for (final complaint in complaints) ...[
              ServicesComplaintsComplaintCard(
                complaint: complaint,
                onOpen: () => _showDetails(complaint, l10n),
                onAction: () => _handleAction(complaint, l10n),
                onEscalate: () => _escalate(complaint, l10n),
                escalation: _escalationOf(complaint),
                overdue: _isOverdue(complaint),
              ),
              const SizedBox(height: 12),
            ],
          ScrollFx(child: servicesComplaintsResolutionBanner(l10n)),
        ],
      )),
    );
  }

  List<ServicesComplaintsServiceComplaint> _filteredComplaints() {
    final query = _searchController.text.trim().toLowerCase();
    return _complaints.where((complaint) {
      final matchesFilter = switch (_selectedFilter) {
        1 => complaint.status == ServicesComplaintsComplaintStatus.investigating,
        2 => complaint.status == ServicesComplaintsComplaintStatus.waiting,
        3 => complaint.status == ServicesComplaintsComplaintStatus.closed,
        4 => _escalationOf(complaint) != null &&
            _escalationOf(complaint)!.status != ServicesEscalationStatus.decided,
        5 => _isOverdue(complaint),
        _ => true,
      };
      final text = [
        complaint.id,
        complaint.client,
        complaint.provider,
        complaint.service,
      ].join(' ').toLowerCase();
      return matchesFilter && (query.isEmpty || text.contains(query));
    }).toList();
  }

  Widget _buildSearch(AppLocalizations l10n) {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: l10n.servicesComplaintSearchHint,
        prefixIcon: const MotionIcon(Icons.search),
        suffixIcon: const MotionIcon(Icons.tune),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
      ),
    );
  }

  Widget _buildFilters(AppLocalizations l10n) {
    final labels = [
      l10n.servicesComplaintFilterAll,
      l10n.servicesComplaintFilterInvestigating,
      l10n.servicesComplaintFilterWaiting,
      l10n.servicesComplaintFilterClosed,
      l10n.localeName.startsWith('ar') ? 'عند الرئيس' : 'With head',
      l10n.localeName.startsWith('ar') ? 'متأخرة' : 'Overdue',
    ];
    final counts = [
      _complaints.length,
      _complaints.where((item) => item.status == ServicesComplaintsComplaintStatus.investigating).length,
      _complaints.where((item) => item.status == ServicesComplaintsComplaintStatus.waiting).length,
      _complaints.where((item) => item.status == ServicesComplaintsComplaintStatus.closed).length,
      _complaints.where((item) => _escalationOf(item) != null && _escalationOf(item)!.status != ServicesEscalationStatus.decided).length,
      _complaints.where(_isOverdue).length,
    ].map((count) => '$count').toList();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < labels.length; index++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 7),
              child: ChoiceChip(
                selected: _selectedFilter == index,
                onSelected: (_) => setState(() => _selectedFilter = index),
                showCheckmark: false,
                selectedColor: AppColors.primaryDark,
                backgroundColor: AppColors.surface,
                side: BorderSide(
                  color: _selectedFilter == index
                      ? AppColors.ink
                      : AppColors.cardBorder,
                ),
                labelStyle: TextStyle(
                  color: _selectedFilter == index
                      ? Colors.white
                      : AppColors.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(labels[index]),
                    const SizedBox(width: 5),
                    CountText(counts[index]),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showDetails(
    ServicesComplaintsServiceComplaint complaint,
    AppLocalizations l10n,
  ) async {
    final isArabic = l10n.localeName.startsWith('ar');
    ReviewTimer.open('ticket', complaint.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SafeArea(
        child: ServicesComplaintsServiceComplaintDetailsSheet(
          complaint: complaint,
          l10n: l10n,
          isArabic: isArabic,
          onCall: (phone) => _callParty(phone, l10n),
          onChat: (name) => _openPartyChat(complaint, name),
          onResolve: () => _resolveComplaint(complaint, l10n),
        ),
      ),
    );
  }

  Future<void> _handleAction(
    ServicesComplaintsServiceComplaint complaint,
    AppLocalizations l10n,
  ) async {
    if (complaint.status == ServicesComplaintsComplaintStatus.closed) {
      await _showDetails(complaint, l10n);
      return;
    }
    if (complaint.status == ServicesComplaintsComplaintStatus.investigating) {
      _openPartiesConversation(complaint, l10n);
      return;
    }
    await _confirmAction(complaint, l10n.servicesComplaintReassign, l10n);
  }

  Future<void> _confirmAction(
    ServicesComplaintsServiceComplaint complaint,
    String title,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(l10n.servicesComplaintActionConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.logoutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.productConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final previousStatus = complaint.status;
      final previousAction = complaint.action;
      setState(() {
        complaint.status = ServicesComplaintsComplaintStatus.investigating;
        complaint.action = l10n.servicesComplaintContactParties;
      });
      final saved = await _persistComplaintActions(l10n);
      if (!saved) {
        if (mounted) {
          setState(() {
            complaint.status = previousStatus;
            complaint.action = previousAction;
          });
        }
        return;
      }
      _showMessage(l10n.servicesComplaintActionRecorded);
    }
  }

  Future<void> _resolveComplaint(
    ServicesComplaintsServiceComplaint complaint,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.servicesComplaintInvestigateAndResolve),
        content: Text(l10n.servicesComplaintActionConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.logoutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.productConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final previousStatus = complaint.status;
    final previousAction = complaint.action;
    setState(() {
      complaint.status = ServicesComplaintsComplaintStatus.closed;
      complaint.action = l10n.servicesComplaintShowResolution;
    });
    final saved = await _closeAndPersist(complaint, l10n);
    if (!saved) {
      if (mounted) {
        setState(() {
          complaint.status = previousStatus;
          complaint.action = previousAction;
        });
      }
      return;
    }
    if (mounted) {
      Navigator.of(context).pop();
      _showMessage(l10n.servicesComplaintActionRecorded);
    }
  }

  Future<bool> _persistComplaintActions(AppLocalizations l10n) async {
    try {
      await _saveComplaintActions();
      return true;
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services complaints',
        context: ErrorDescription('while saving a complaint action'),
      ));
      if (mounted) _showMessage(l10n.servicesAccountSaveError('$error'));
      return false;
    }
  }

  Future<void> _escalate(
    ServicesComplaintsServiceComplaint complaint,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ServicesComplaintsServicesComplaintEscalationSheet(
        complaint: complaint,
        l10n: l10n,
      ),
    );
    if (confirmed != true || !mounted) return;
    final reason = await askProductEscalationReason(
      context,
      isArabic: l10n.localeName.startsWith('ar'),
    );
    if (reason == null || !mounted) return;
    try {
      await _escalationStore.escalate(
        kind: ServicesEscalationKind.complaint,
        refId: complaint.id,
        title: complaint.service,
        subject: complaint.description,
        reason: reason,
      );
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services complaints',
        context: ErrorDescription('while escalating to the head supervisor'),
      ));
      _showMessage(l10n.localeName.startsWith('ar')
          ? 'تعذر رفع الشكوى لرئيس المشرفين'
          : 'Could not escalate to the head supervisor');
      return;
    }
    final previousEscalated = complaint.escalated;
    setState(() => complaint.escalated = true);
    final saved = await _persistComplaintActions(l10n);
    if (!saved && mounted) {
      setState(() => complaint.escalated = previousEscalated);
    }
    await ServicesActivityLog().tryRecord(
      action: 'complaint_escalated',
      subject: complaint.id,
      details: reason,
    );
    await _loadEscalations();
    _showMessage(l10n.servicesComplaintEscalatedNotice(complaint.id));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _callParty(String phone, AppLocalizations l10n) async {
    final opened = await launchUrl(
      Uri(scheme: 'tel', path: phone.replaceAll(' ', '')),
    );
    if (!opened && mounted) _showMessage(l10n.servicesContactUnavailable);
  }

  /// A real server chat with the complainant or the service provider.
  void _openPartyChat(ServicesComplaintsServiceComplaint complaint, String name) {
    final ticketId = int.tryParse(complaint.id.replaceAll(RegExp(r'[^0-9]'), ''));
    if (ticketId == null) return;
    final toProvider = name == complaint.provider && name != complaint.client;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdOwnerChatScreen(
          adId: 0,
          openPath: 'api/SupervisorForSR/complaints/$ticketId/chat',
          withRole: toProvider ? 'provider' : 'customer',
          title: name,
          subtitle: 'شكوى #CMP-$ticketId',
        ),
      ),
    );
  }

  /// Follow-up: a real chat with the complainant (from which the provider can
  /// be contacted via the details).
  void _openPartiesConversation(
    ServicesComplaintsServiceComplaint complaint,
    AppLocalizations l10n,
  ) {
    _openPartyChat(complaint, complaint.client);
  }
}
