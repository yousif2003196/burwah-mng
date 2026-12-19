import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_audit_store.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_add_supervisor_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_scope_screen.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_audit_record.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/supervisor_log_pdf_exporter.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_account_cards.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_activity.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_ad_preview_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_profile_cards.dart';

class HeadSupervisorSupervisorDetailsScreen extends StatefulWidget {
  final HeadSupervisorRecord supervisor;
  final SupervisorDetailsActions actions;

  const HeadSupervisorSupervisorDetailsScreen({
    super.key,
    required this.supervisor,
    this.actions = const SupervisorDetailsActions(),
  });

  @override
  State<HeadSupervisorSupervisorDetailsScreen> createState() =>
      _HeadSupervisorSupervisorDetailsScreenState();
}

/// The supervisors list's own actions, run from inside the details page.
/// All null in the old local mode.
class SupervisorDetailsActions {
  const SupervisorDetailsActions({
    this.onToggleSuspension,
    this.onEditPermissions,
    this.onMessage,
    this.onRequestDeletion,
  });

  final Future<void> Function()? onToggleSuspension;
  final Future<void> Function()? onEditPermissions;
  final Future<void> Function()? onMessage;
  final Future<void> Function()? onRequestDeletion;
}

class _HeadSupervisorSupervisorDetailsScreenState
    extends State<HeadSupervisorSupervisorDetailsScreen> {
  String _filter = 'all';
  String _searchQuery = '';
  final _activitySearchController = TextEditingController();
  late Future<List<HeadSupervisorAuditRecord>> _recordsFuture;
  Future<HeadSupervisorAccountInfo>? _accountFuture;
  bool _accountBusy = false;

  /// The supervisor's server id when signed in as executive manager,
  /// otherwise `null`.
  /// مدير حركة: صلاحياته كاملة على محافظته، مش مدن وصلاحيات إعلانات زي
  /// مشرف القسم (شاشة النطاق كانت بترجع «ده مش مشرف قسم»).
  bool get _isTrafficManager =>
      widget.supervisor.accountId == HeadSupervisorApiDataSource.trafficManagerAccount;

  int? get _serverId => HeadSupervisorApiDataSource.canUse
      ? HeadSupervisorApiDataSource.numberFrom(widget.supervisor.id)
      : null;

  @override
  void initState() {
    super.initState();
    HeadSupervisorAuditStore.revision.addListener(_refreshRecords);
    _recordsFuture = _loadRecords();
    _accountFuture = _loadAccount();
  }

  Future<HeadSupervisorAccountInfo>? _loadAccount() {
    final id = _serverId;
    return id == null
        ? null
        : sl<HeadSupervisorApiDataSource>().getSupervisorAccount(id);
  }

  /// Number of log rows requested from the server; "load more" increases it
  /// (limit 500).
  int _take = 100;
  static const _maxTake = 500;

  Future<List<HeadSupervisorAuditRecord>> _loadRecords() async {
    final serverId = _serverId;
    if (serverId != null) {
      return sl<HeadSupervisorApiDataSource>()
          .getSupervisorActivity(serverId, take: _take);
    }
    final records = await HeadSupervisorAuditStore().getRecent(limit: 1000);
    return records
        .where((record) =>
            record.subjectId == widget.supervisor.id ||
            record.subjectId == widget.supervisor.id.replaceFirst('#', '') ||
            record.subjectId == 'ALL-SUPERVISORS')
        .toList(growable: false);
  }

  void _refreshRecords() {
    if (mounted) {
      setState(() {
        _recordsFuture = _loadRecords();
        _accountFuture = _loadAccount();
      });
    }
  }

  bool _exporting = false;

  /// Exports the visible log (after the filter and search) as an Arabic PDF.
  Future<void> _exportPdf(List<SupervisorActivity> activities) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final filterLabel = switch (_filter) {
        'supervisor_decision' => 'قرارات المشرف',
        'head_action' => 'إجراءات المدير التنفيذي',
        'broadcast' => 'التوجيهات',
        _ => 'السجل الكامل',
      };
      await SupervisorLogPdfExporter.share(
        supervisorName: widget.supervisor.name,
        supervisorId: widget.supervisor.id,
        department: widget.supervisor.department,
        filterLabel: _searchQuery.trim().isEmpty
            ? filterLabel
            : '$filterLabel — بحث: ${_searchQuery.trim()}',
        rows: [
          for (final activity in activities)
            SupervisorLogPdfRow(
              time: activity.time,
              category: activity.category,
              title: activity.title,
              details: activity.description,
            ),
        ],
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'supervisor log pdf',
      ));
      if (mounted) {
        _notice(headSupervisorText(context,
            arabic: 'تعذر تجهيز ملف PDF. تأكد من الاتصال بالإنترنت وحاول مرة أخرى.',
            english: 'Could not prepare the PDF. Check your connection and try again.'));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _statusFor(HeadSupervisorAccountInfo? info) {
    if (info == null) return widget.supervisor.status;
    if (info.deletionPending) return 'طلب حذف عند الأدمن';
    if (info.frozen) return 'معلق مؤقتاً';
    return 'نشط ميدانياً';
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _runAccountAction(
    Future<void> Function(HeadSupervisorApiDataSource api, int id) call,
    String success,
  ) async {
    final id = _serverId;
    if (id == null || _accountBusy) return;
    setState(() => _accountBusy = true);
    try {
      await call(sl<HeadSupervisorApiDataSource>(), id);
      if (!mounted) return;
      _notice(success);
      _refreshRecords();
    } on HeadSupervisorApiRejection catch (rejection) {
      if (mounted) _notice(rejection.message);
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor account control',
      ));
      if (mounted) _notice('تعذر تنفيذ الإجراء على السيرفر. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  Future<void> _resetPassword() async {
    final formKey = GlobalKey<FormState>();
    final controller = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(headSupervisorText(dialogContext,
            arabic: 'كلمة مرور جديدة لـ ${widget.supervisor.name}',
            english: 'New password for ${widget.supervisor.name}')),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: controller,
              obscureText: true,
              autofocus: true,
              validator: (value) => supervisorPasswordError(dialogContext, value ?? ''),
              decoration: InputDecoration(
                labelText: headSupervisorText(dialogContext,
                    arabic: 'كلمة المرور', english: 'Password'),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              headSupervisorText(dialogContext,
                  arabic: 'سيخرج المشرف من كل أجهزته ويدخل بكلمة المرور الجديدة.',
                  english: 'The supervisor will be signed out everywhere.'),
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(headSupervisorText(dialogContext, arabic: 'إلغاء', english: 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, controller.text);
              }
            },
            child: Text(headSupervisorText(dialogContext, arabic: 'حفظ', english: 'Save')),
          ),
        ],
      ),
    );
    if (password == null || !mounted) return;
    await _runAccountAction(
      (api, id) => api.resetSupervisorPassword(id, password),
      'تم تغيير كلمة المرور وإنهاء جلسات ${widget.supervisor.name}.',
    );
  }

  Future<void> _endSessions() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(headSupervisorText(dialogContext,
            arabic: 'إنهاء جلسات المشرف', english: 'End supervisor sessions')),
        content: Text(headSupervisorText(dialogContext,
            arabic: 'سيُطلب من ${widget.supervisor.name} تسجيل الدخول من جديد على كل الأجهزة.',
            english: '${widget.supervisor.name} will have to sign in again on every device.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(headSupervisorText(dialogContext, arabic: 'إلغاء', english: 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(headSupervisorText(dialogContext, arabic: 'إنهاء الجلسات', english: 'End sessions')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAccountAction(
      (api, id) => api.endSupervisorSessions(id),
      'تم إنهاء جلسات ${widget.supervisor.name} على كل الأجهزة.',
    );
  }

  @override
  void dispose() {
    HeadSupervisorAuditStore.revision.removeListener(_refreshRecords);
    _activitySearchController.dispose();
    super.dispose();
  }

  List<SupervisorActivity> _activitiesFor(
    List<HeadSupervisorAuditRecord> records, {
    bool applyFilter = true,
  }) {
    final activities = records.map((record) {
      final group = _groupOf(record.kind);
      final icon = record.opensAd
          ? Icons.campaign_outlined
          : switch (group) {
              'head_action' => Icons.manage_accounts_outlined,
              'broadcast' => Icons.forward_to_inbox_outlined,
              _ => Icons.fact_check_outlined,
            };
      final occurredAt = record.occurredAt.toLocal();
      final formattedDate =
          '${occurredAt.year}-${occurredAt.month.toString().padLeft(2, '0')}-${occurredAt.day.toString().padLeft(2, '0')} ${occurredAt.hour.toString().padLeft(2, '0')}:${occurredAt.minute.toString().padLeft(2, '0')}';
      return SupervisorActivity(
        id: record.opensAd
            ? '#AD-${record.refId}'
            : record.department.isNotEmpty
                ? record.department
                : _actionLabel(record.actionKey, record.kind),
        category: record.department,
        title: record.title,
        description: record.details,
        status: 'مسجل',
        time: formattedDate,
        icon: icon,
        kind: group,
        adId: record.opensAd ? record.refId : null,
      );
    }).toList(growable: false);
    final filtered = !applyFilter || _filter == 'all'
        ? activities
        : activities.where((item) => item.kind == _filter).toList();
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return filtered;
    return filtered
        .where((item) => [
              item.id,
              item.category,
              item.title,
              item.description,
              item.status,
            ].any((value) => value.toLowerCase().contains(query)))
        .toList();
  }

  /// First letter of the first and last word of the name.
  static String _initials(String name, String fallback) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return fallback;
    if (words.length == 1) return words.first.characters.first;
    return '${words.first.characters.first}${words.last.characters.first}';
  }

  /// A readable name for the action type instead of the raw key (created_…,
  /// used_ad_…).
  static String _actionLabel(String key, String kind) {
    final k = key.toLowerCase();
    const exact = {
      'ad_approved': 'قبول إعلان',
      'ad_rejected': 'رفض إعلان',
      'ad_suspended': 'تعليق إعلان',
      'ad_returned': 'إعادة للمراجعة',
      'used_ad_approved': 'قبول إعلان مستعمل',
      'used_ad_rejected': 'رفض إعلان مستعمل',
      'used_ad_suspended': 'تعليق إعلان مستعمل',
      'used_ad_restored': 'استرجاع إعلان',
      'used_ad_edit_requested': 'طلب تعديل',
      'complaint_closed': 'إغلاق شكوى',
      'boss_broadcast': 'تعميم',
    };
    if (exact.containsKey(k)) return exact[k]!;
    if (k.startsWith('created')) return 'إنشاء';
    if (k.startsWith('promotion_')) return 'ترويج';
    if (k.startsWith('used_request_')) return 'طلب مستعمل';
    if (k.startsWith('vip_banner_')) return 'بنر VIP';
    if (k.contains('escalat')) return 'تصعيد';
    if (k.startsWith('boss_')) return 'إجراء المدير التنفيذي';
    return kind == 'broadcast' ? 'تعميم' : 'إجراء';
  }

  /// Unified log category for all departments (server or old local log).
  static String _groupOf(String kind) => switch (kind) {
        'head_action' || 'supervisor_management' => 'head_action',
        'broadcast' => 'broadcast',
        _ => 'supervisor_decision',
      };

  Future<void> _loadMore() async {
    if (_take >= _maxTake) return;
    setState(() {
      _take = (_take + 100).clamp(100, _maxTake);
      _recordsFuture = _loadRecords();
    });
  }

  /// Runs one of the list actions, then refreshes the account and the log.
  Future<void> _runListAction(Future<void> Function()? action) async {
    if (action == null || _accountBusy) return;
    await action();
    if (mounted) _refreshRecords();
  }

  /// Preview of the ad linked to the supervisor's decision (read only).
  Future<void> _openAd(int adId) async {
    final future = sl<HeadSupervisorApiDataSource>().getAdPreview(adId);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => FutureBuilder<HeadSupervisorAdPreview>(
        future: future,
        builder: (sheetContext, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(
                height: 220, child: Center(child: CircularProgressIndicator()));
          }
          final ad = snapshot.data;
          if (snapshot.hasError || ad == null) {
            final error = snapshot.error;
            return SizedBox(
              height: 200,
              child: Center(
                child: Text(
                    error is HeadSupervisorApiRejection
                        ? error.message
                        : headSupervisorText(sheetContext,
                            arabic: 'تعذر تحميل الإعلان #$adId.',
                            english: 'Could not load ad #$adId.'),
                    style: TextStyle(color: AppColors.textSecondary)),
              ),
            );
          }
          return SupervisorAdPreviewSheet(ad: ad);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(headSupervisorText(context, arabic: 'بيانات المشرف', english: 'Supervisor details'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        children: [
          FutureBuilder<HeadSupervisorAccountInfo>(
            future: _accountFuture,
            builder: (context, account) => ScrollFx(child: SupervisorDetailsProfileCard(
            name: widget.supervisor.name,
            id: widget.supervisor.id,
            department: widget.supervisor.department,
            status: _statusFor(account.data),
            avatar: _initials(widget.supervisor.name, widget.supervisor.avatar),
            color: widget.supervisor.color,
            email: widget.supervisor.email,
            phone: widget.supervisor.phone,
            // مدير الحركة ملوش نطاق خاص بيه (نطاقه = نطاقات مشرفينه)؛ المشرف: ملخص محافظاته، والتفاصيل في الكارت اللي تحت.
            area: _isTrafficManager ? '' : widget.supervisor.area,
            city: _isTrafficManager ? '' : widget.supervisor.city,
            scopeText: _isTrafficManager
                ? ''
                : widget.supervisor.areasText.isNotEmpty
                    ? supervisorAreasShort(widget.supervisor.areasText, arabic: Directionality.of(context) == TextDirection.rtl)
                    : widget.supervisor.scopeText,
          )),
          ),
          if (!_isTrafficManager) ...[
            const SizedBox(height: 12),
            SupervisorAreasDetails(widget.supervisor.areasText, fallback: widget.supervisor.scopeText, margin: EdgeInsets.zero),
          ],
          const SizedBox(height: 12),
          FutureBuilder<HeadSupervisorAccountInfo>(
            future: _accountFuture,
            builder: (context, account) => SupervisorActionsCard(
              suspended: account.data?.frozen ?? widget.supervisor.status.contains('معلق'),
              deletionPending: account.data?.deletionPending ?? false,
              info: account.data,
              busy: _accountBusy,
              onToggleSuspension: widget.actions.onToggleSuspension == null
                  ? null
                  : () => _runListAction(widget.actions.onToggleSuspension),
              onEditPermissions: widget.actions.onEditPermissions == null
                  ? null
                  : () => _runListAction(widget.actions.onEditPermissions),
              onMessage: widget.actions.onMessage == null
                  ? null
                  : () => _runListAction(widget.actions.onMessage),
              onRequestDeletion: widget.actions.onRequestDeletion == null
                  ? null
                  : () => _runListAction(widget.actions.onRequestDeletion),
            ),
          ),
          // النطاق الفعلي (مدن محافظته) وصلاحياته — نفس اللي مدير الحركة بيحدده.
          if (_isTrafficManager) ...[
            const SizedBox(height: 12),
            const _TrafficManagerPermissionsCard(),
          ] else if (_serverId != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
                    builder: (_) => HeadSupervisorScopeScreen(supervisorId: _serverId!),
                  ));
                  if (saved == true && mounted) setState(() => _accountFuture = _loadAccount());
                },
                icon: const Icon(Icons.map_outlined),
                label: Text(
                  headSupervisorText(context, arabic: 'النطاق (المدن) والصلاحيات', english: 'Scope (cities) & permissions'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
          if (_accountFuture != null) ...[
            const SizedBox(height: 12),
            FutureBuilder<HeadSupervisorAccountInfo>(
              future: _accountFuture,
              builder: (context, snapshot) {
                final info = snapshot.data;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (info != null && info.frozen) ...[
                    SupervisorAccessStateCard(info: info),
                    const SizedBox(height: 12),
                  ],
                  if (info != null) ...[
                    SupervisorPerformanceCard(info: info),
                    const SizedBox(height: 12),
                  ],
                  SupervisorAccountControlCard(
                    info: info,
                    loading: snapshot.connectionState != ConnectionState.done,
                    failed: snapshot.hasError,
                    busy: _accountBusy,
                    onResetPassword: _resetPassword,
                    onEndSessions: _endSessions,
                  ),
                ]);
              },
            ),
          ],
          const SizedBox(height: 16),
          FutureBuilder<List<HeadSupervisorAuditRecord>>(
            future: _recordsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Text(headSupervisorText(context,
                    arabic: 'تعذر تحميل سجل إجراءات هذا المشرف.',
                    english: 'Could not load this supervisor’s activity log.'));
              }
              final records = snapshot.data ?? const <HeadSupervisorAuditRecord>[];
              final allActivities = _activitiesFor(records);
              final filterActivities =
                  _activitiesFor(records, applyFilter: false);
              final total = records.length;
              final managementActions = records
                  .where((record) => record.kind == 'supervisor_management')
                  .length;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text(headSupervisorText(context,
                        arabic: 'سجل الإجراءات', english: 'Activity log'),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.ink)),
                  ),
                  SupervisorDetailsCountBadge(label: '${allActivities.length}'),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: headSupervisorText(context, arabic: 'تصدير PDF', english: 'Export PDF'),
                    onPressed: _exporting ? null : () => _exportPdf(allActivities),
                    icon: _exporting
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : MotionIcon(Icons.picture_as_pdf_outlined, size: 20, color: AppColors.infoDark),
                  ),
                  IconButton(
                    tooltip: headSupervisorText(context, arabic: 'تحديث', english: 'Refresh'),
                    onPressed: _refreshRecords,
                    icon: MotionIcon(Icons.refresh, size: 20, color: AppColors.infoDark),
                  ),
                ]),
                // In server mode the real indicators are in the "performance"
                // card above.
                if (_serverId == null) ...[
                const SizedBox(height: 8),
                SupervisorDetailsMainMetricCard(count: total),
                const SizedBox(height: 9),
                Row(children: [
                  Expanded(child: SupervisorDetailsSmallMetricCard(value: '$managementActions', label: headSupervisorText(context, arabic: 'إجراءات إدارة المشرف', english: 'Supervisor management actions'), helper: headSupervisorText(context, arabic: 'محفوظة في سجل المدير التنفيذي', english: 'Saved in the head supervisor audit log'), icon: Icons.manage_accounts_outlined)),
                  const SizedBox(width: 9),
                  Expanded(child: SupervisorDetailsSmallMetricCard(value: '${total - managementActions}', label: headSupervisorText(context, arabic: 'إجراءات أخرى', english: 'Other actions'), helper: headSupervisorText(context, arabic: 'مرتبطة بمعرّف هذا المشرف', english: 'Linked to this supervisor ID'), icon: Icons.history_outlined)),
                ]),
                ],
                const SizedBox(height: 8),
                TextField(
            controller: _activitySearchController,
            textInputAction: TextInputAction.search,
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: InputDecoration(
              hintText: headSupervisorText(context,
                  arabic: 'ابحث في السجل بالاسم أو الرقم أو نوع الإجراء',
                  english: 'Search records by name, ID, or action type'),
              prefixIcon: const MotionIcon(Icons.search, size: 18),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: headSupervisorText(context,
                          arabic: 'مسح البحث', english: 'Clear search'),
                      onPressed: () {
                        _activitySearchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const MotionIcon(Icons.close, size: 18),
                    ),
              filled: true,
              fillColor: AppColors.surface,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.surfaceHighlight),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.surfaceHighlight),
              ),
            ),
                ),
                const SizedBox(height: 8),
                SupervisorActivityFilters(
                  selected: _filter,
                  activities: filterActivities,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: 10),
                if (allActivities.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(headSupervisorText(context,
                        arabic: records.isEmpty
                            ? 'لا توجد إجراءات مسجلة لهذا المشرف حتى الآن.'
                            : 'لا توجد نتائج مطابقة للبحث أو الفلتر المحدد.',
                        english: records.isEmpty
                            ? 'No activity has been recorded for this supervisor yet.'
                            : 'No results match the search or selected filter.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary)),
                  ),
                for (final activity in allActivities) ...[
                  SupervisorActivityCard(
                    activity: activity,
                    onDetails: () => _showActivityDetails(activity),
                    onOpenAd: activity.adId == null || _serverId == null
                        ? null
                        : () => _openAd(activity.adId!),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_serverId != null && records.length >= _take && _take < _maxTake)
                  Center(
                    child: TextButton.icon(
                      onPressed: _loadMore,
                      icon: const MotionIcon(Icons.expand_more, size: 18),
                      label: Text(headSupervisorText(context,
                          arabic: 'تحميل إجراءات أقدم', english: 'Load older actions')),
                    ),
                  ),
              ]);
            },
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const MotionIcon(Icons.format_list_bulleted, size: 17),
            label: Text(headSupervisorText(context, arabic: 'العودة لقائمة المشرفين', english: 'Back to supervisors')),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
          ),
        ],
      ),
    );
  }

  void _showActivityDetails(SupervisorActivity activity) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(activity.title, textAlign: TextAlign.right, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.ink)),
            const SizedBox(height: 8),
            Text('${activity.id} • ${supervisorActivityText(context, activity.category)}', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            Text(supervisorActivityText(context, activity.description), textAlign: TextAlign.right, style: TextStyle(height: 1.6, color: AppColors.textSecondary)),
            const SizedBox(height: 14),
            Text('${supervisorActivityText(context, activity.status)} • ${supervisorActivityText(context, activity.time)}', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

/// What a traffic manager can do (no scope of their own: their supervisors' areas). Shown
/// instead of the city/ad permissions of a section supervisor.
class _TrafficManagerPermissionsCard extends StatelessWidget {
  const _TrafficManagerPermissionsCard();

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    final items = [
      t('يضيف مشرفينه في أي محافظة ويحدد مدنهم', 'Adds their supervisors in any governorate and sets their cities'),
      t('يحدد صلاحيات مشرفينه ويغيّر كلمات مرورهم', 'Sets their permissions and passwords'),
      t('يعلّق مشرفينه أو يرجّعهم وينهي جلساتهم', 'Suspends or reactivates them and ends their sessions'),
      t('يتابع ويتدخل في طلبات وقرارات مشرفينه', 'Follows and overrides the requests and decisions of their supervisors'),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.admin_panel_settings_outlined, size: 20, color: AppColors.infoDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(t('صلاحيات مدير الحركة', 'Traffic manager permissions'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          t('ملوش نطاق خاص بيه: بيغطي بنطاقات مشرفينه', 'No scope of their own: covers their supervisors\' areas'),
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 8),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check_circle_outline, size: 16, color: AppColors.successDark),
              const SizedBox(width: 6),
              Expanded(child: Text(item, style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary))),
            ]),
          ),
      ]),
    );
  }
}
