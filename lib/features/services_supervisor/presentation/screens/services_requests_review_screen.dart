import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_provider_api_data_source.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_request_api_data_source.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_head_escalation.dart' show askProductEscalationReason;
import 'package:barwah_app/features/services_supervisor/data/datasources/service_provider_catalog.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_activity_log.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_escalation_store.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_provider.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_request_details_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/requests_review/requests_review_decision_confirmation_sheet.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/requests_review/requests_review_misc.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/requests_review/requests_review_service_request_card.dart';

class ServicesRequestsReviewScreen extends StatefulWidget {
  const ServicesRequestsReviewScreen({super.key});

  @override
  State<ServicesRequestsReviewScreen> createState() =>
      _ServicesRequestsReviewScreenState();
}

class _ServicesRequestsReviewScreenState
    extends State<ServicesRequestsReviewScreen> {
  RequestsReviewServiceCategory? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _resolvedRequestIds = {};
  final Map<String, List<String>> _requestComments = {};
  final Map<String, ServiceProvider> _assignedProviders = {};
  final Map<String, ({bool approved, String? reason})> _decisions = {};
  bool _isLoading = true;
  bool _showArchive = false;

  // Real backend mode: requests come from the server instead of the demo list.
  final bool _remote = AuthSession.isSignedIn;
  List<RequestsReviewServiceRequest> _requests = requestsReviewServiceRequests;
  bool _remoteFailed = false;
  Timer? _remoteTimer;
  StreamSubscription<RealtimeNotification>? _remoteLive;

  Future<void> _loadRemote() async {
    try {
      final api = ServicesRequestApiDataSource(
          apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'));
      final pending = await api.load('pending');
      final approved = await api.load('approved');
      final rejected = [
        ...await api.load('rejected'),
        ...await api.load('suspended').catchError((Object e) {
          debugPrint('Suspended list unavailable: $e');
          return <ServicesRemoteRequest>[];
        }),
      ];
      if (!mounted) return;
      setState(() {
        _requests = [
          ...pending.map(requestsReviewFromRemote),
          ...approved.map(requestsReviewFromRemote),
          ...rejected.map(requestsReviewFromRemote),
        ];
        _resolvedRequestIds
          ..clear()
          ..addAll(approved.map((r) => 'SRV-${r.id}'))
          ..addAll(rejected.map((r) => 'SRV-${r.id}'));
        _decisions.removeWhere((key, _) => !_resolvedRequestIds.contains(key));
        for (final r in approved) {
          _decisions['SRV-${r.id}'] = (approved: true, reason: null);
        }
        for (final r in rejected) {
          final why = r.rejectionReason.isEmpty ? null : r.rejectionReason;
          _decisions['SRV-${r.id}'] = (
            approved: false,
            reason: r.status == 'Suspended' && why != null
                ? 'معلّق: $why'
                : why
          );
        }
        _remoteFailed = false;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Services requests load failed: $error');
      if (!mounted) return;
      setState(() {
        _remoteFailed = _requests.isEmpty || identical(_requests, requestsReviewServiceRequests);
        if (_remoteFailed) _requests = const [];
        _isLoading = false;
      });
    }
  }
  final _escalationStore = ServicesEscalationStore();
  Map<String, ServicesEscalation> _escalations = const {};

  ServicesEscalation? _escalationOf(RequestsReviewServiceRequest r) =>
      _escalations[ServicesEscalation.keyOf(ServicesEscalationKind.request, r.id)];

  Future<void> _loadEscalations() async {
    try {
      final all = await _escalationStore.refresh();
      if (mounted) setState(() => _escalations = all);
    } on Object catch (error) {
      debugPrint('Services escalations unavailable: $error');
    }
  }

  Future<void> _suspendRequest(
    RequestsReviewServiceRequest request,
    AppLocalizations l10n,
  ) async {
    final isArabic = l10n.localeName.startsWith('ar');
    final reason = await askProductEscalationReason(context, isArabic: isArabic);
    if (reason == null || !mounted) return;
    if (_remote) {
      try {
        await ServicesRequestApiDataSource(
                apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'))
            .suspendRequest(requestsReviewRemoteId(request), reason);
      } on Object catch (error) {
        debugPrint('Services suspend failed: $error');
        if (mounted) AppSnackBar.showError(context, 'تعذر تعليق الطلب');
        return;
      }
    }
    if (_remote) await _loadRemote();
    if (!mounted) return;
    AppSnackBar.showSuccess(context, 'تم تعليق الطلب ${request.id}.');
  }

  Future<void> _escalateRequest(
    RequestsReviewServiceRequest request,
    AppLocalizations l10n,
  ) async {
    final isArabic = l10n.localeName.startsWith('ar');
    final reason = await askProductEscalationReason(context, isArabic: isArabic);
    if (reason == null || !mounted) return;
    if (_remote) {
      try {
        await ServicesRequestApiDataSource(
                apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'))
            .escalateRequest(requestsReviewRemoteId(request), reason);
      } on Object catch (error) {
        debugPrint('Services escalate failed: $error');
        if (mounted) AppSnackBar.showError(context, 'تعذر رفع الطلب لرئيس المشرفين');
        return;
      }
    }
    try {
      await _escalationStore.escalate(
        kind: ServicesEscalationKind.request,
        refId: request.id,
        title: isArabic ? request.serviceAr : request.serviceEn,
        subject: isArabic ? request.descriptionAr : request.descriptionEn,
        reason: reason,
      );
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services request review',
        context: ErrorDescription('while escalating a request'),
      ));
      if (mounted) {
        AppSnackBar.showError(
          context,
          isArabic ? 'تعذر رفع الطلب لرئيس المشرفين' : 'Could not escalate',
        );
      }
      return;
    }
    await ServicesActivityLog().tryRecord(
      action: 'request_escalated',
      subject: request.id,
      details: reason,
    );
    await _loadEscalations();
    if (!mounted) return;
    AppSnackBar.showSuccess(
      context,
      isArabic
          ? 'تم رفع الطلب ${request.id} إلى رئيس المشرفين.'
          : 'Request ${request.id} sent to the head supervisor.',
    );
  }

  @override
  void dispose() {
    _remoteTimer?.cancel();
    _remoteLive?.cancel();
    LocalEventStore.revision.removeListener(_loadEscalations);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (_remote) {
      _requests = const [];
      _loadRemote();
      ServicesProviderApiDataSource.refreshCatalog();
      _remoteTimer =
          Timer.periodic(const Duration(seconds: 45), (_) => _loadRemote());
      _remoteLive = RealtimeHub.instance.notifications
          .where((n) => n.type == 'service_review')
          .listen((_) => _loadRemote());
    } else {
      _loadReviewState();
    }
    _loadEscalations();
    LocalEventStore.revision.addListener(_loadEscalations);
  }

  Future<void> _loadReviewState() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(requestsReviewStorageKey);
      if (encoded != null) {
        final state = jsonDecode(encoded) as Map<String, dynamic>;
        final decisions = state['decisions'] as Map<String, dynamic>? ?? {};
        for (final entry in decisions.entries) {
          final value = entry.value as Map<String, dynamic>;
          _decisions[entry.key] = (
            approved: value['approved'] as bool? ?? false,
            reason: value['reason'] as String?,
          );
          _resolvedRequestIds.add(entry.key);
        }
        final comments = state['comments'] as Map<String, dynamic>? ?? {};
        for (final entry in comments.entries) {
          _requestComments[entry.key] = (entry.value as List).cast<String>();
        }
        final assigned = state['assignments'] as Map<String, dynamic>? ?? {};
        for (final entry in assigned.entries) {
          for (final provider in serviceProviders) {
            if (provider.id == entry.value) {
              _assignedProviders[entry.key] = provider;
              break;
            }
          }
        }
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services request review',
        context: ErrorDescription('while loading saved review decisions'),
      ));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveReviewState() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      requestsReviewStorageKey,
      jsonEncode({
        'decisions': {
          for (final entry in _decisions.entries)
            entry.key: {'approved': entry.value.approved, 'reason': entry.value.reason},
        },
        'comments': _requestComments,
        'assignments': {
          for (final entry in _assignedProviders.entries)
            entry.key: entry.value.id,
        },
      }),
    );
    if (!saved) throw StateError('Could not save services review data.');
  }

  Future<void> _restoreRequest(RequestsReviewServiceRequest request) async {
    if (_remote) {
      if (_decisions[request.id]?.approved != false) {
        AppSnackBar.showError(
            context, 'لا يمكن إعادة طلب معتمد، لأنه ظاهر للمزودين بالفعل.');
        return;
      }
      try {
        await ServicesRequestApiDataSource(
                apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'))
            .returnRequest(requestsReviewRemoteId(request), 'أعاده المشرف للمراجعة');
        if (!mounted) return;
        setState(() => _showArchive = false);
        await _loadRemote();
        if (mounted) AppSnackBar.showSuccess(context, 'رجع الطلب لقائمة المراجعة.');
      } on Object catch (error) {
        debugPrint('Services restore failed: $error');
        if (mounted) AppSnackBar.showError(context, 'تعذرت إعادة الطلب.');
      }
      return;
    }
    final decision = _decisions[request.id];
    setState(() {
      _resolvedRequestIds.remove(request.id);
      _decisions.remove(request.id);
      _showArchive = false;
    });
    try {
      await _saveReviewState();
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services request review',
        context: ErrorDescription('while restoring a reviewed request'),
      ));
      if (mounted) {
        setState(() {
          _resolvedRequestIds.add(request.id);
          if (decision != null) _decisions[request.id] = decision;
          _showArchive = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_remote && _remoteFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('تعذر تحميل طلبات الخدمات'),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () {
                setState(() => _isLoading = true);
                _loadRemote();
              },
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }
    final pendingRequests = _requests
        .where((request) => !_resolvedRequestIds.contains(request.id))
        .toList();
    final archiveRequests = _requests
        .where((request) => _resolvedRequestIds.contains(request.id))
        .toList();
    final query = _searchController.text.trim().toLowerCase();
    final sourceRequests = (_showArchive ? archiveRequests : pendingRequests)
        .where((request) {
          if (query.isEmpty) return true;
          final searchableText = [
            request.id,
            request.serviceAr,
            request.serviceEn,
            request.providerAr,
            request.providerEn,
            request.locationAr,
            request.locationEn,
          ].join(' ').toLowerCase();
          return searchableText.contains(query);
        })
        .toList();
    final requests = sourceRequests
        .where((request) =>
            _selectedCategory == null || request.category == _selectedCategory)
        .toList();

    return BrandRefreshIndicator(
      onRefresh: _loadRemote,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        ScrollFx(child: requestsReviewHeading(l10n, pendingRequests.length)),
        const SizedBox(height: 14),
        ScrollFx(child: RequestsReviewSummary(l10n: l10n, pendingCount: pendingRequests.length, decisions: _decisions)),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: Text(l10n.servicesReviewTitle),
              icon: const MotionIcon(Icons.pending_actions_outlined),
            ),
            ButtonSegment(
              value: true,
              label: Text(
                l10n.localeName.startsWith('ar') ? 'الأرشيف' : 'Archive',
              ),
              icon: const MotionIcon(Icons.archive_outlined),
            ),
          ],
          selected: {_showArchive},
          onSelectionChanged: (selection) =>
              setState(() => _showArchive = selection.first),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: isArabic
                ? 'ابحث برقم الطلب أو الخدمة أو مقدمها'
                : 'Search request number, service, or provider',
            prefixIcon: const MotionIcon(Icons.search_rounded),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: isArabic ? 'مسح البحث' : 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const MotionIcon(Icons.close_rounded),
                  ),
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
        ),
        const SizedBox(height: 14),
        ScrollFx(child: _buildCategoryFilters(l10n, sourceRequests)),
        const SizedBox(height: 14),
        if (requests.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: Text(
              l10n.servicesRequestsEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final request in requests) ...[
            RequestsReviewServiceRequestCard(
              request: request,
              isArabic: isArabic,
              onApprove: () async =>
                  _confirmDecision(request, approved: true, l10n: l10n),
              onReject: () async =>
                  _confirmDecision(request, approved: false, l10n: l10n),
              onDetails: () => _showDetails(request, isArabic, l10n),
              commentCount: _requestComments[request.id]?.length ?? 0,
              onComment: () => _addComment(request, l10n),
              archived: _showArchive,
              decisionLabel: _decisions[request.id]?.approved == true
                  ? l10n.servicesRequestApproved
                  : _decisions[request.id]?.reason == null
                      ? l10n.servicesRequestRejected
                      : l10n.servicesRequestRejectedWithReason(
                          _decisions[request.id]!.reason!,
                        ),
              onRestore: () => _restoreRequest(request),
              escalation: _escalationOf(request),
              onEscalate: () => _escalateRequest(request, l10n),
              onSuspend: () => _suspendRequest(request, l10n),
            ),
            const SizedBox(height: 14),
          ],
      ],
    ));
  }

  Widget _buildCategoryFilters(
    AppLocalizations l10n,
    List<RequestsReviewServiceRequest> requests,
  ) {
    final categories =
        <({String label, RequestsReviewServiceCategory? category, int count})>[
      (label: l10n.servicesFilterAll, category: null, count: requests.length),
      (
        label: l10n.servicesFilterMaintenance,
        category: RequestsReviewServiceCategory.maintenance,
        count: requests
            .where(
              (request) => request.category == RequestsReviewServiceCategory.maintenance,
            )
            .length,
      ),
      (
        label: l10n.servicesFilterElectrical,
        category: RequestsReviewServiceCategory.electrical,
        count: requests
            .where(
              (request) => request.category == RequestsReviewServiceCategory.electrical,
            )
            .length,
      ),
      (
        label: l10n.servicesFilterMoving,
        category: RequestsReviewServiceCategory.moving,
        count: requests
            .where((request) => request.category == RequestsReviewServiceCategory.moving)
            .length,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in categories)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 7),
              child: RequestsReviewCategoryChip(
                label: item.label,
                count: item.count,
                selected: _selectedCategory == item.category,
                onTap: () => setState(() => _selectedCategory = item.category),
              ),
            ),
        ],
      ),
    );
  }

  Future<bool> _confirmDecision(
    RequestsReviewServiceRequest request, {
    required bool approved,
    required AppLocalizations l10n,
  }) async {
    final decision = await showModalBottomSheet<RequestsReviewDecisionResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RequestsReviewDecisionConfirmationSheet(
        request: request,
        approved: approved,
        l10n: l10n,
        isArabic: l10n.localeName.startsWith('ar'),
        onConfirm: (reason) => Navigator.of(context).pop(
          RequestsReviewDecisionResult(approved: approved, rejectionReason: reason),
        ),
      ),
    );
    if (decision == null || !mounted) return false;
    return _applyDecision(
      request,
      approved: decision.approved,
      rejectionReason: decision.rejectionReason,
      l10n: l10n,
    );
  }

  Future<void> _addComment(
    RequestsReviewServiceRequest request,
    AppLocalizations l10n,
  ) async {
    final comment = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RequestsReviewRequestCommentSheet(
        comments: _requestComments[request.id] ?? const [],
        l10n: l10n,
      ),
    );
    if (comment == null || !mounted) return;
    final previousComments = List<String>.from(
      _requestComments[request.id] ?? const [],
    );
    setState(() {
      _requestComments.putIfAbsent(request.id, () => []).add(comment);
    });
    try {
      await _saveReviewState();
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services request review',
        context: ErrorDescription('while saving a request comment'),
      ));
      if (mounted) {
        setState(() {
          if (previousComments.isEmpty) {
            _requestComments.remove(request.id);
          } else {
            _requestComments[request.id] = previousComments;
          }
        });
        AppSnackBar.showError(
          context,
          l10n.servicesAccountSaveError('$error'),
        );
      }
      return;
    }
    AppSnackBar.showSuccess(context, l10n.servicesCommentSaved);
  }

  Future<bool> _applyDecision(
    RequestsReviewServiceRequest request, {
    required bool approved,
    String? rejectionReason,
    required AppLocalizations l10n,
  }) async {
    if (!mounted) return false;
    if (_remote) {
      try {
        final api = ServicesRequestApiDataSource(
            apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'));
        final id = requestsReviewRemoteId(request);
        if (approved) {
          await api.approve(id);
        } else {
          await api.reject(id, rejectionReason ?? '');
        }
      } catch (error) {
        debugPrint('Services decision failed: $error');
        if (mounted) AppSnackBar.showError(context, 'تعذر تنفيذ القرار، حاول مرة أخرى.');
        return false;
      }
    }
    setState(() {
      _resolvedRequestIds.add(request.id);
      _decisions[request.id] = (approved: approved, reason: rejectionReason);
    });
    try {
      if (!_remote) await _saveReviewState();
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services request review',
        context: ErrorDescription('while saving a review decision'),
      ));
      if (mounted) {
        setState(() {
          _resolvedRequestIds.remove(request.id);
          _decisions.remove(request.id);
        });
        AppSnackBar.showError(
          context,
          l10n.servicesAccountSaveError('$error'),
        );
      }
      return false;
    }
    AppSnackBar.showSuccess(
      context,
      approved
          ? l10n.servicesRequestApproved
          : l10n.servicesRequestRejectedWithReason(rejectionReason ?? ''),
    );
    await ServicesActivityLog().tryRecord(
      action: approved ? 'request_approved' : 'request_rejected',
      subject: request.id,
      details: rejectionReason ?? '',
    );
    return true;
  }

  Future<void> _showDetails(
    RequestsReviewServiceRequest request,
    bool isArabic,
    AppLocalizations l10n,
  ) {
    final title = isArabic ? request.serviceAr : request.serviceEn;
    final provider = isArabic ? request.providerAr : request.providerEn;
    final description =
        isArabic ? request.descriptionAr : request.descriptionEn;
    final location = isArabic ? request.locationAr : request.locationEn;
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServicesRequestDetailsScreen(
          fullDataPath:
              _remote ? 'api/SupervisorForSR/details/${requestsReviewRemoteId(request)}' : null,
          reference: request.id,
          service: title,
          provider: provider,
          description: description,
          location: location,
          requestedAt: isArabic ? request.timeAr : request.timeEn,
          phone: request.phone,
          price: request.price,
          diagnosticFee: request.diagnosticFee,
          workFee: request.workFee,
          icon: request.icon,
          photoUrls: request.photoUrls,
          loadCategoryOptions: _remote
              ? () => ServicesRequestApiDataSource(
                      apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'))
                  .categoryOptions(requestsReviewRemoteId(request))
              : null,
          onSaveCategory: _remote
              ? (id) async {
                  try {
                    await ServicesRequestApiDataSource(
                            apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'))
                        .updateCategory(requestsReviewRemoteId(request), id);
                    if (mounted) _loadRemote();
                    return true;
                  } catch (error) {
                    debugPrint('Update category failed: $error');
                    return false;
                  }
                }
              : null,
          onRequestInfo: _remote
              ? (message) async {
                  try {
                    await ServicesRequestApiDataSource(
                            apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'))
                        .requestInfo(requestsReviewRemoteId(request), message);
                    return true;
                  } catch (error) {
                    debugPrint('Request info failed: $error');
                    return false;
                  }
                }
              : null,
          onAssign: (provider) async {
            if (_remote) {
              try {
                await ServicesProviderApiDataSource.reassign(
                  requestId: requestsReviewRemoteId(request),
                  providerId: provider.id,
                  reason: 'إسناد من مشرف الخدمات',
                );
                if (mounted) {
                  setState(() => _assignedProviders[request.id] = provider);
                  _loadRemote();
                }
                return true;
              } catch (error) {
                debugPrint('Reassign failed: $error');
                if (mounted) {
                  AppSnackBar.showError(context, 'تعذر إسناد الطلب لمقدم الخدمة.');
                }
                return false;
              }
            }
            final previousProvider = _assignedProviders[request.id];
            setState(() => _assignedProviders[request.id] = provider);
            try {
              await _saveReviewState();
              return true;
            } catch (error, stackTrace) {
              FlutterError.reportError(FlutterErrorDetails(
                exception: error,
                stack: stackTrace,
                library: 'services request review',
                context: ErrorDescription('while saving provider assignment'),
              ));
              if (mounted) {
                setState(() {
                  if (previousProvider == null) {
                    _assignedProviders.remove(request.id);
                  } else {
                    _assignedProviders[request.id] = previousProvider;
                  }
                });
                AppSnackBar.showError(
                  context,
                  l10n.servicesAccountSaveError('$error'),
                );
              }
              return false;
            }
          },
          assignedProvider: _assignedProviders[request.id],
          initialCategory: request.category.name,
          onConfirm: () async =>
              _applyDecision(request, approved: true, l10n: l10n),
        ),
      ),
    );
  }
}
