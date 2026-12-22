import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_request_store.dart';
import 'package:barwah_app/features/admin/data/services/head_access_policy.dart';
import 'package:barwah_app/features/admin/domain/entities/admin_request.dart';
import 'package:barwah_app/features/admin/domain/entities/head_account.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_audit_store.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_roster_store.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_audit_record.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_supervisor_details_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_governorates_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_traffic_manager_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_unassigned_supervisors_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_setup_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/traffic_managers/head_add_traffic_manager_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_add_supervisor_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_broadcast_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_delete_supervisor_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_edit_permissions_sheet.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_suspend_supervisor_sheet.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisors/head_supervisor_card.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisors/head_supervisors_header.dart';

class HeadSupervisorSupervisorsScreen extends StatefulWidget {
  final String initialFilter;

  const HeadSupervisorSupervisorsScreen({
    super.key,
    this.initialFilter = 'all',
  });

  @override
  State<HeadSupervisorSupervisorsScreen> createState() =>
      _HeadSupervisorSupervisorsScreenState();
}

class _HeadSupervisorSupervisorsScreenState
    extends State<HeadSupervisorSupervisorsScreen> {
  final _rosterStore = HeadSupervisorRosterStore();
  final _searchController = TextEditingController();
  String _searchQuery = '';
  late String _filter;
  /// القسم المعروض: managers (مديرين الحركة) / couriers (مشرفين المناديب) /
  /// departments (مشرفين الأقسام والمالية) / support (فريق الدعم).
  String _section = 'managers';
  // الحساب الحقيقي يبدأ فاضي لحد ما السيرفر يرد (مفيش أسماء تجريبية تظهر كأنها حقيقية).
  List<HeadSupervisorRecord> _supervisors = HeadSupervisorApiDataSource.canUse
      ? <HeadSupervisorRecord>[]
      : List.of(HeadSupervisorRosterStore.defaultRoster);
  bool _loading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    HeadSupervisorRosterStore.revision.addListener(_loadSupervisors);
    _loadSupervisors();
  }

  @override
  void dispose() {
    HeadSupervisorRosterStore.revision.removeListener(_loadSupervisors);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSupervisors() async {
    try {
      final records = await _rosterStore.getAll();
      if (!mounted) return;
      setState(() {
        _supervisors = records.isEmpty && !HeadSupervisorApiDataSource.canUse
            ? List.of(HeadSupervisorRosterStore.defaultRoster)
            // المدير التنفيذي متحكم في كل طاقم الإشراف: مديرين الحركة، ومشرفين
            // المناديب، ومشرفين الأقسام والمالية، وفريق الدعم (كل قسم في تبويب).
            : List.of(records);
        _loading = false;
        _loadFailed = false;
      });
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor roster',
      ));
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
        // لو السيرفر وقع ما نعرضش قائمة قديمة أو تجريبية كأنها الحالية.
        if (HeadSupervisorApiDataSource.canUse) _supervisors = [];
      });
    }
  }

  Future<bool> _saveRoster() async {
    try {
      await _rosterStore.saveAll(_supervisors);
      return true;
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor roster',
      ));
      if (mounted) _showNotice('تعذر حفظ التغييرات في قائمة المشرفين.');
      return false;
    }
  }

  Future<bool> _recordManagementAction({
    required HeadSupervisorRecord supervisor,
    required String title,
    required String details,
  }) async {
    // الحساب الحقيقي: السيرفر بيسجل الإجراء في سجل المشرف بنفسه.
    if (HeadSupervisorApiDataSource.canUse) return true;
    try {
      final occurredAt = DateTime.now();
      await HeadSupervisorAuditStore().record(
        HeadSupervisorAuditRecord(
          id: 'head-supervisor-${supervisor.id}-$title-${occurredAt.microsecondsSinceEpoch}',
          subjectId: supervisor.id,
          kind: 'supervisor_management',
          title: title,
          details: 'المنفذ: المدير التنفيذي. $details',
          department: supervisor.department,
          occurredAt: occurredAt,
        ),
      );
      return true;
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor management audit',
      ));
      if (mounted) {
        _showNotice('تم حفظ التغيير، لكن تعذر تسجيله في سجل التدقيق.');
      }
      return false;
    }
  }

  static bool _isTrafficManager(HeadSupervisorRecord s) =>
      s.accountId == HeadSupervisorApiDataSource.trafficManagerAccount;

  static String _sectionOf(HeadSupervisorRecord s) => _isTrafficManager(s)
      ? 'managers'
      : s.accountId == HeadSupervisorApiDataSource.couriersAccount
          ? 'couriers'
          : s.accountId == HeadSupervisorApiDataSource.supportAccount
              ? 'support'
              : 'departments';

  /// حسابات ليها شاشاتها وصلاحياتها الثابتة: الزرار عندها = كلمة المرور والجلسات.
  static bool _fixedRole(HeadSupervisorRecord s) => _sectionOf(s) != 'departments';

  /// مشرف قسم أو مناديب: ينفع يتنقل بين مديرين الحركة.
  static bool _transferable(HeadSupervisorRecord s) =>
      _sectionOf(s) == 'couriers' || (_sectionOf(s) == 'departments' && s.accountId != 'finance');

  List<HeadSupervisorRecord> get _sectionSupervisors =>
      _supervisors.where((s) => !HeadSupervisorApiDataSource.canUse || _sectionOf(s) == _section).toList();

  List<HeadSupervisorRecord> get _visibleSupervisors {
    return _sectionSupervisors.where((supervisor) {
      final matchesFilter = switch (_filter) {
        'active' => !supervisor.suspended && !supervisor.deletionPending,
        'suspended' => supervisor.suspended,
        'deletion_pending' => supervisor.deletionPending,
        'review_ads' => supervisor.reviewAds,
        _ when _filter.startsWith('area:') =>
          supervisor.governorates.contains(_filter.substring('area:'.length)),
        _ when _filter.startsWith('department:') =>
          supervisor.department.trim() ==
              _filter.substring('department:'.length),
        _ => true,
      };
      final query = _searchQuery.trim().toLowerCase();
      final matchesSearch = query.isEmpty || [
        supervisor.name,
        supervisor.id,
        supervisor.department,
        headManagerKindLabel(context, supervisor.managerKind),
        supervisor.email,
        supervisor.phone,
        supervisor.area,
        supervisor.city,
        supervisor.areasText,
      ].any((value) => value.toLowerCase().contains(query));
      return matchesFilter && matchesSearch;
    }).toList();
  }

  List<HeadSupervisorsFilter> _filters(BuildContext context) {
    final pool = _sectionSupervisors;
    final active = pool
        .where((item) => !item.suspended && !item.deletionPending)
        .length;
    final suspended = pool.where((item) => item.suspended).length;
    final deletionPending =
        pool.where((item) => item.deletionPending).length;
    final reviewAds = pool.where((item) => item.reviewAds).length;
    final filters = <HeadSupervisorsFilter>[
      HeadSupervisorsFilter('all', headSupervisorText(context, arabic: 'الكل', english: 'All'), pool.length, Icons.people_outline),
      HeadSupervisorsFilter('active', headSupervisorText(context, arabic: 'نشط', english: 'Active'), active, Icons.check_circle_outline),
      HeadSupervisorsFilter(
          'suspended', headSupervisorText(context, arabic: 'معلّق', english: 'Suspended'), suspended, Icons.pause_circle_outline),
      HeadSupervisorsFilter(
          'deletion_pending', headSupervisorText(context, arabic: 'طلبات حذف', english: 'Deletion requests'), deletionPending, Icons.delete_outline),
      HeadSupervisorsFilter('review_ads', headSupervisorText(context, arabic: 'صلاحية مراجعة الإعلانات', english: 'Ad review access'), reviewAds,
          Icons.verified_outlined),
    ];
    final departments = pool
        .map((supervisor) => supervisor.department.trim())
        .where((department) => department.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    // فلتر بالمحافظة.
    final governorates = pool
        .expand((supervisor) => supervisor.governorates)
        .toSet()
        .toList()
      ..sort();
    filters.addAll(governorates.map((area) => HeadSupervisorsFilter(
          'area:$area',
          area,
          pool.where((s) => s.governorates.contains(area)).length,
          Icons.location_city_outlined,
        )));
    filters.addAll(departments.map((department) => HeadSupervisorsFilter(
          'department:$department',
          _departmentLabel(context, department),
          pool
              .where((supervisor) =>
                  supervisor.department.trim() == department)
              .length,
          Icons.apartment_outlined,
        )));
    return filters;
  }

  String _departmentLabel(BuildContext context, String department) => switch (department) {
        'قسم التجار والمتاجر المعتمدة' => headSupervisorText(context, arabic: department, english: 'Merchants and approved stores'),
        'قسم المنتجات الجديدة' => headSupervisorText(context, arabic: 'قسم المنتجات', english: 'Products'),
        'قسم المستعمل وخدمة وصلي' => headSupervisorText(context, arabic: department, english: 'Used goods and Wasalny'),
        'قسم طلبات الخدمات الميدانية والصيانة' => headSupervisorText(context, arabic: department, english: 'Field services and maintenance'),
        'قسم التجار' => headSupervisorText(context, arabic: department, english: 'Merchants'),
        'قسم المنتجات' => headSupervisorText(context, arabic: department, english: 'Products'),
        'قسم وصلني' => headSupervisorText(context, arabic: department, english: 'Wasalny'),
        'قسم الخدمات' => headSupervisorText(context, arabic: department, english: 'Services'),
        _ => department,
      };

  /// A direct directive to one supervisor: a real notification that reaches
  /// them and is recorded in their activity log.
  Future<void> _messageSupervisor(HeadSupervisorRecord supervisor) async {
    if (supervisor.suspended || supervisor.deletionPending) {
      _showNotice(headSupervisorText(context,
          arabic: 'الحساب ${supervisor.suspended ? 'معلّق' : 'عليه طلب حذف'}، والتوجيه يوصل للمشرفين النشطين فقط.',
          english: 'Directions reach active supervisors only.'));
      return;
    }
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          HeadSupervisorBroadcastSheet(initialSupervisorId: supervisor.id),
    );
    if (sent == true && mounted) {
      _showNotice(headSupervisorText(context,
          arabic: 'تم إرسال التوجيه إلى ${supervisor.name}.',
          english: 'Direction sent to ${supervisor.name}.'));
    }
  }

  void _showNotice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// The server API when signed in as executive manager, otherwise `null`
  /// (local mode).
  HeadSupervisorApiDataSource? get _api => HeadSupervisorApiDataSource.canUse
      ? sl<HeadSupervisorApiDataSource>()
      : null;

  /// Runs a server request and shows the failure message. Returns `true` on
  /// success.
  Future<bool> _callServer(
    Future<void> Function(HeadSupervisorApiDataSource api) call,
    String failure,
  ) async {
    final api = _api;
    if (api == null) return true;
    try {
      await call(api);
      return true;
    } on HeadSupervisorApiRejection catch (rejection) {
      if (mounted) _showNotice(rejection.message);
      return false;
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor api',
      ));
      if (mounted) _showNotice(failure);
      return false;
    }
  }

  /// The supervisor's server id from the display id (#SUP-12).
  int? _serverId(HeadSupervisorRecord supervisor) =>
      HeadSupervisorApiDataSource.numberFrom(supervisor.id);

  void _openDetails(HeadSupervisorRecord supervisor) {
    if (_isTrafficManager(supervisor)) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => HeadTrafficManagerScreen(
          manager: supervisor,
          onOpenRecord: () => _openRecord(supervisor),
        ),
      ));
      return;
    }
    _openRecord(supervisor);
  }

  /// السجل الرقابي + الإجراءات (للمدير الحركة أو المالية).
  void _openRecord(HeadSupervisorRecord supervisor) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HeadSupervisorSupervisorDetailsScreen(
          supervisor: supervisor,
          // Same actions as the list, on the latest copy of the supervisor at
          // tap time.
          actions: SupervisorDetailsActions(
            onToggleSuspension: () => _withCurrent(supervisor.id, _changeStatus),
            onEditPermissions: () => _withCurrent(supervisor.id, _editPermissions),
            onMessage: () => _withCurrent(supervisor.id, _messageSupervisor),
            onRequestDeletion: () => _withCurrent(supervisor.id, _requestDeletion),
          ),
        ),
      ),
    );
  }

  Future<void> _withCurrent(
    String id,
    Future<void> Function(HeadSupervisorRecord supervisor) action,
  ) async {
    final current = _supervisors.where((item) => item.id == id).firstOrNull;
    if (current == null) {
      _showNotice('المشرف مش موجود في القائمة الحالية، حدّث الصفحة.');
      return;
    }
    await action(current);
  }

  Future<void> _addSupervisor() async {
    if (!await ensureHeadPermission(context, HeadPermission.manageSupervisors)) {
      return;
    }
    // HS_AddTM: على الحساب الحقيقي الإضافة بقت «إضافة مدير حركة» (مدير الحركة بيضيف مشرفينه).
    if (_api != null) {
      final message = await showAddTrafficManagerSheet(context);
      if (!mounted || message == null) return;
      await _loadSupervisors();
      _showNotice(message);
      return;
    }
    final draft = await showModalBottomSheet<HeadSupervisorDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HeadSupervisorAddSupervisorSheet(),
    );
    if (!mounted || draft == null) return;
    final normalizedEmail = draft.email.trim().toLowerCase();
    if (_supervisors.any((supervisor) =>
        supervisor.email.trim().toLowerCase() == normalizedEmail)) {
      _showNotice('هذا البريد مسجل بالفعل لمشرف آخر.');
      return;
    }
    if (_api != null) {
      final created = await _callServer(
        (api) => api.addSupervisor(
          fullName: draft.name,
          email: normalizedEmail,
          phoneNumber: draft.phone,
          password: draft.password,
          accountId: HeadSupervisorRecord.accountForDepartment(draft.department),
          canReviewAds: draft.reviewAds,
          canHideAds: draft.hideAds,
          governorate: draft.governorate,
          city: draft.city,
        ),
        'تعذر إنشاء حساب المشرف على السيرفر.',
      );
      if (!created) return;
      await _loadSupervisors();
      _showNotice('تمت إضافة ${draft.name}. يدخل بالبريد $normalizedEmail وكلمة المرور التي حددتها.');
      return;
    }
    final supervisor = HeadSupervisorRecord(
            id: '#SUP-${400 + _supervisors.length}',
            name: draft.name,
            department: draft.department,
            status: 'نشط ميدانياً',
            metric: 'مشرف جديد',
            score: '',
            avatar: draft.name.substring(0, 1),
            color: AppColors.primaryDark,
            email: normalizedEmail,
            phone: draft.phone,
            reviewAds: draft.reviewAds,
            hideAds: draft.hideAds,
            area: draft.governorate.isEmpty ? 'القاهرة' : draft.governorate,
            city: draft.city.isEmpty ? 'القاهرة' : draft.city,
            accountId: HeadSupervisorRecord.accountForDepartment(draft.department),
          );
    setState(() => _supervisors.insert(0, supervisor));
    if (!await _saveRoster()) return;
    final audited = await _recordManagementAction(
      supervisor: supervisor,
      title: 'إضافة مشرف',
      details:
          'تمت إضافة ${supervisor.name} وتفعيل صلاحيات ${supervisor.department}.',
    );
    if (audited) _showNotice('تمت إضافة المشرف وتفعيل صلاحياته.');
  }

  Future<void> _requestDeletion(HeadSupervisorRecord supervisor) async {
    if (!await ensureHeadPermission(context, HeadPermission.manageSupervisors)) {
      return;
    }
    if (supervisor.deletionPending) {
      _showNotice('طلب حذف ${supervisor.name} قيد مراجعة الإدارة العليا.');
      return;
    }
    final draft = await showModalBottomSheet<HeadSupervisorDeletionDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HeadSupervisorDeleteSupervisorSheet(
        supervisorId: supervisor.id,
        name: supervisor.name,
        department: supervisor.department,
        avatar: supervisor.avatar,
        avatarColor: supervisor.color,
      ),
    );
    if (!mounted || draft == null) return;
    final deleteId = _serverId(supervisor);
    if (_api != null && deleteId != null) {
      final sent = await _callServer(
        (api) => api.deleteSupervisor(
          deleteId,
          reasonCategory: draft.reason,
          notes: draft.notes,
          administrativeRecordNumber:
              draft.caseReference.isEmpty ? null : draft.caseReference,
        ),
        'تعذر إرسال طلب الحذف إلى السيرفر.',
      );
      if (!sent || !mounted) return;
    }
    final requestId = draft.caseReference.isEmpty
        ? 'DEL-${DateTime.now().millisecondsSinceEpoch}'
        : draft.caseReference;
    setState(() {
      final index = _supervisors.indexOf(supervisor);
      _supervisors[index] = supervisor.copyWith(
        deletionPending: true,
        deletionRequestId: requestId,
        deletionReason: draft.reason,
        deletionNotes: draft.notes,
      );
    });
    if (!await _saveRoster()) return;
    if (_api != null) {
      // The server recorded the request and shows it to the admin for approval.
      _showNotice('تم رفع طلب حذف ${supervisor.name} إلى الأدمن للاعتماد.');
      return;
    }
    final audited = await _recordManagementAction(
      supervisor: _supervisors.firstWhere((item) => item.id == supervisor.id),
      title: 'رفع طلب حذف مشرف',
      details:
          'رقم الطلب: $requestId. السبب: ${draft.reason}. التفاصيل: ${draft.notes}',
    );
    try {
      await AdminRequestStore().submit(AdminRequest(
        id: 'deletion-$requestId',
        kind: AdminRequestKind.deletion,
        titleAr: 'طلب حذف مشرف',
        titleEn: 'Supervisor deletion request',
        detailsAr: 'حذف ${supervisor.name} (${supervisor.department}). السبب: ${draft.reason}. ${draft.notes}',
        detailsEn: 'Delete ${supervisor.name} (${supervisor.department}). Reason: ${draft.reason}. ${draft.notes}',
        fromAr: 'المدير التنفيذي',
        fromEn: 'Executive manager',
        origin: 'head',
        refId: supervisor.id,
        createdAt: DateTime.now(),
      ));
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'admin deletion request',
      ));
      _showNotice('تم حفظ الطلب لكن تعذر إرساله للأدمن.');
      return;
    }
    if (audited) {
      _showNotice('تم رفع طلب الحذف $requestId إلى الإدارة العليا للمراجعة.');
    }
  }

  Future<void> _editPermissions(HeadSupervisorRecord supervisor) async {
    if (!await ensureHeadPermission(context, HeadPermission.manageSupervisors)) {
      return;
    }
    // مدير الحركة: الزرار يفتح نوعه (تجار/تشغيلي/عام) وحسابات المشرفين اللي تحته.
    // كلمة المرور والجلسات ليهم زرايرهم في السجل الرقابي.
    if (_isTrafficManager(supervisor)) {
      final managerId = _serverId(supervisor);
      if (managerId == null) {
        _showNotice('تعذر تحديد رقم مدير الحركة على السيرفر.');
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => HeadTmSetupScreen(managerId: managerId),
      ));
      if (mounted && _api != null) await _loadSupervisors();
      return;
    }
    // حسابات القسم الثابت (مناديب/دعم): الزرار عندها = كلمة المرور والجلسات.
    if (_api != null && _fixedRole(supervisor)) {
      await _managerAccess(supervisor);
      return;
    }
    final permissions = await showModalBottomSheet<HeadSupervisorPermissionsDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HeadSupervisorEditPermissionsSheet(supervisor: supervisor),
    );
    if (!mounted || permissions == null) return;
    final permissionsId = _serverId(supervisor);
    if (_api != null && permissionsId != null) {
      final saved = await _callServer(
        (api) => api.updatePermissions(
          permissionsId,
          accountId:
              HeadSupervisorRecord.accountForDepartment(permissions.department),
          // فاضي = النطاق زي ما هو (السيرفر بيتجاهل الأجزاء الفاضية).
          geographicScope: permissions.area.isEmpty
              ? ''
              : '${permissions.area}/${permissions.city}',
          canReviewAds: permissions.reviewAds,
          canHideAds: permissions.hideAds,
        ),
        'تعذر حفظ الصلاحيات على السيرفر.',
      );
      if (!saved || !mounted) return;
    }
    final previousDepartment = supervisor.department;
    final previousArea = supervisor.area;
    final previousCity = supervisor.city;
    setState(() {
      final index = _supervisors.indexOf(supervisor);
      _supervisors[index] = supervisor.copyWith(
        department: permissions.department,
        area: permissions.area,
        city: permissions.city,
        reviewAds: permissions.reviewAds,
        hideAds: permissions.hideAds,
      );
    });
    if (!await _saveRoster()) return;
    final audited = await _recordManagementAction(
      supervisor: _supervisors.firstWhere((item) => item.id == supervisor.id),
      title: 'تعديل صلاحيات مشرف',
      details: 'القسم: $previousDepartment ← ${permissions.department}. '
          'النطاق الجغرافي: $previousArea/$previousCity ← '
          '${permissions.area}/${permissions.city}. '
          'مراجعة الإعلانات: ${permissions.reviewAds ? 'مسموحة' : 'موقوفة'}. '
          'إخفاء الإعلانات: ${permissions.hideAds ? 'مسموح' : 'موقوف'}.',
    );
    if (_api != null) await _loadSupervisors();
    if (audited) {
      _showNotice('تم تحديث صلاحيات ${supervisor.name} ونطاقه المكاني.');
    }
  }

  /// كلمة مرور جديدة لمدير الحركة (وبتنهي جلساته)، أو إنهاء جلساته بس.
  Future<void> _managerAccess(HeadSupervisorRecord supervisor) async {
    final id = _serverId(supervisor);
    if (id == null) return;
    final controller = TextEditingController();
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String t(String ar, String en) => headSupervisorText(dialogContext, arabic: ar, english: en);
        return AlertDialog(
          title: Text(t('كلمة المرور والجلسات', 'Password and sessions')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                _isTrafficManager(supervisor)
                    ? t('مدير الحركة ليه كل الصلاحيات على مشرفينه.', 'The traffic manager has full permissions over their supervisors.')
                    : t('صلاحيات الحساب ده ثابتة حسب قسمه.', 'This account\'s permissions are fixed by its department.'),
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: InputDecoration(
                labelText: t('كلمة مرور جديدة (8 حروف على الأقل)', 'New password (8+ characters)'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(t('إلغاء', 'Cancel'))),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'logout'),
              child: Text(t('خروج من كل الأجهزة', 'Log out everywhere')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'password'),
              child: Text(t('تغيير كلمة المرور', 'Change password')),
            ),
          ],
        );
      },
    );
    final password = controller.text;
    if (!mounted || choice == null) return;
    if (choice == 'password') {
      if (password.length < 8) {
        _showNotice('كلمة المرور لازم تكون 8 حروف على الأقل.');
        return;
      }
      final ok = await _callServer((api) => api.resetSupervisorPassword(id, password),
          'تعذر تغيير كلمة المرور على السيرفر.');
      if (ok) _showNotice('اتغيرت كلمة مرور ${supervisor.name} واتقفلت كل جلساته.');
    } else {
      final ok = await _callServer((api) => api.endSupervisorSessions(id),
          'تعذر إنهاء الجلسات على السيرفر.');
      if (ok) _showNotice('اتسجل خروج ${supervisor.name} من كل الأجهزة.');
    }
  }

  /// نقل مشرف لمدير حركة تاني (محافظته ومدنه بيفضلوا زي ما هم).
  Future<void> _transfer(HeadSupervisorRecord supervisor) async {
    if (!await ensureHeadPermission(context, HeadPermission.manageSupervisors)) return;
    final api = _api;
    final id = _serverId(supervisor);
    if (api == null || id == null) return;
    List<Map<String, dynamic>> managers;
    try {
      managers = (await api.getTrafficManagers()).where((m) => m['isFrozen'] != true).toList();
    } catch (_) {
      if (mounted) _showNotice('تعذر تحميل مديرين الحركة.');
      return;
    }
    if (!mounted) return;
    if (managers.isEmpty) {
      _showNotice('مفيش مديرين حركة نشطين.');
      return;
    }
    int? picked;
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setLocal) {
        String t(String ar, String en) => headSupervisorText(dialogContext, arabic: ar, english: en);
        return AlertDialog(
          title: Text(t('نقل ${supervisor.name}', 'Move ${supervisor.name}')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t('هيبقى تبع مدير الحركة اللي تختاره، ومحافظته ومدنه بيفضلوا زي ما هم.',
                      'They report to the chosen manager; their governorate and cities stay the same.'),
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              for (final m in managers)
                RadioListTile<int>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: (m['id'] as num).toInt(),
                  groupValue: picked,
                  onChanged: (v) => setLocal(() => picked = v),
                  title: Text('${m['name'] ?? ''}'),
                  subtitle: '${m['governorate'] ?? ''}'.isEmpty ? null : Text(t('مشرفينه في: ${m['governorate']}', 'Supervisors in: ${m['governorate']}')),
                ),
              TextField(
                controller: note,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: t('ملاحظة (اختياري)', 'Note (optional)'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(t('إلغاء', 'Cancel'))),
            FilledButton(
              onPressed: picked == null ? null : () => Navigator.pop(dialogContext, true),
              child: Text(t('نقل', 'Move')),
            ),
          ],
        );
      }),
    );
    final text = note.text.trim();
    if (ok != true || picked == null || !mounted) return;
    try {
      final message = await api.transferSupervisor(managerId: picked!, supervisorId: id, note: text);
      if (!mounted) return;
      await _loadSupervisors();
      _showNotice(message.isEmpty ? 'تم النقل.' : message);
    } on HeadSupervisorApiRejection catch (rejection) {
      if (mounted) _showNotice(rejection.message);
    } catch (_) {
      if (mounted) _showNotice('تعذر نقل المشرف، حاول تاني.');
    }
  }

  Future<void> _changeStatus(HeadSupervisorRecord supervisor) async {
    if (!await ensureHeadPermission(context, HeadPermission.manageSupervisors)) {
      return;
    }
    if (supervisor.suspended) {
      final reactivate = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(headSupervisorText(context, arabic: 'إعادة تفعيل المشرف', english: 'Reactivate supervisor')),
          content: Text(headSupervisorText(context, arabic: 'هل تريد إعادة تفعيل صلاحيات ${supervisor.name}؟', english: 'Reactivate access for ${supervisor.name}?')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(headSupervisorText(context, arabic: 'إلغاء', english: 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(headSupervisorText(context, arabic: 'إعادة التفعيل', english: 'Reactivate'))),
          ],
        ),
      );
      final reactivateId = _serverId(supervisor);
      if (reactivate == true && mounted && _api != null && reactivateId != null) {
        final done = await _callServer(
          (api) => api.reactivateSupervisor(reactivateId),
          'تعذر إعادة تفعيل المشرف على السيرفر.',
        );
        if (!done) return;
        await _loadSupervisors();
        _showNotice('تمت إعادة تفعيل ${supervisor.name}.');
        return;
      }
      if (reactivate == true && mounted) {
        setState(() {
          final index = _supervisors.indexOf(supervisor);
          _supervisors[index] = supervisor.copyWith(
            suspended: false,
            suspensionDuration: '',
            suspensionReason: '',
          );
        });
        if (!await _saveRoster()) return;
        final audited = await _recordManagementAction(
          supervisor: _supervisors.firstWhere((item) => item.id == supervisor.id),
          title: 'إعادة تفعيل مشرف',
          details: 'تمت إعادة تفعيل حساب ${supervisor.name}.',
        );
        if (audited) _showNotice('تمت إعادة تفعيل ${supervisor.name}.');
      }
      return;
    }

    final suspension = await showModalBottomSheet<HeadSupervisorSuspensionDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HeadSupervisorSuspendSupervisorSheet(
        supervisorId: supervisor.id,
        name: supervisor.name,
        department: supervisor.department,
        avatar: supervisor.avatar,
        avatarColor: supervisor.color,
      ),
    );
    if (!mounted || suspension == null) return;
    final suspendId = _serverId(supervisor);
    if (_api != null && suspendId != null) {
      final suspended = await _callServer(
        (api) => api.suspendSupervisor(
          suspendId,
          duration: suspension.duration,
          reason: suspension.reason,
        ),
        'تعذر تعليق المشرف على السيرفر.',
      );
      if (!suspended || !mounted) return;
    }
    setState(() {
      final index = _supervisors.indexOf(supervisor);
      _supervisors[index] = supervisor.copyWith(
        suspended: true,
        suspensionDuration: suspension.duration,
        suspensionReason: suspension.reason,
      );
    });
    if (!await _saveRoster()) return;
    // The server computes "suspended until ..." from the duration.
    if (_api != null) await _loadSupervisors();
    final audited = await _recordManagementAction(
      supervisor: _supervisors.firstWhere((item) => item.id == supervisor.id),
      title: 'تعليق مشرف',
      details: 'تم تعليق ${supervisor.name} لمدة ${suspension.duration}. '
          'السبب: ${suspension.reason}.',
    );
    if (audited) {
      _showNotice('تم تعليق المشرف لمدة ${suspension.duration} وتوثيق السبب.');
    }
  }

  /// تبويبات طاقم الإشراف عند المدير التنفيذي.
  Widget _sectionBar(BuildContext context) {
    String t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);
    int count(String key) => _supervisors.where((s) => _sectionOf(s) == key).length;
    final sections = <(String, String, IconData)>[
      ('managers', t('مديرين الحركة', 'Traffic managers'), Icons.hub_outlined),
      ('couriers', t('مشرفين المناديب', 'Couriers supervisors'), Icons.delivery_dining_outlined),
      ('departments', t('مشرفين الأقسام', 'Department supervisors'), Icons.apartment_outlined),
      ('support', t('فريق الدعم', 'Support team'), Icons.support_agent_outlined),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (key, label, icon) in sections)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              avatar: Icon(icon, size: 18, color: _section == key ? Colors.white : AppColors.primaryDark),
              label: Text('$label (${count(key)})',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _section == key ? Colors.white : AppColors.ink)),
              selected: _section == key,
              selectedColor: AppColors.primaryDark,
              showCheckmark: false,
              onSelected: (_) => setState(() {
                _section = key;
                _filter = 'all';
              }),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadFailed && _supervisors.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            MotionIcon(Icons.cloud_off_outlined, size: 36, color: AppColors.textSecondary),
            const SizedBox(height: 10),
            Text(
                headSupervisorText(context,
                    arabic: 'تعذر تحميل قائمة المشرفين من السيرفر.',
                    english: 'Could not load supervisors from the server.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                setState(() => _loading = true);
                _loadSupervisors();
              },
              icon: const MotionIcon(Icons.refresh, size: 18, color: Colors.white),
              label: Text(headSupervisorText(context,
                  arabic: 'إعادة المحاولة', english: 'Retry')),
            ),
          ]),
        ),
      );
    }
    final supervisors = _visibleSupervisors;
    return RefreshIndicator(
      onRefresh: _loadSupervisors,
      child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        ScrollFx(child: HeadSupervisorsHeading(
          count: _supervisors.length,
          onAdd: _addSupervisor,
        )),
        const SizedBox(height: 12),
        if (_api != null) ...[
          _sectionBar(context),
          const SizedBox(height: 12),
        ],
        if (_api == null || _section == 'managers') SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _addSupervisor,
            icon: const MotionIcon(Icons.person_add_alt_1, size: 20, color: Colors.white),
            label: Text(
                headSupervisorText(context,
                    arabic: _api != null ? 'إضافة مدير حركة' : 'إضافة مشرف جديد',
                    english: _api != null ? 'Add a traffic manager' : 'Add a new supervisor'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
        if (_api == null || _section == 'managers') const SizedBox(height: 12),
        // القرار 2: المشرفين اللي ملهمش مدير حركة المدير التنفيذي بيوزّعهم.
        if (_api != null) HeadGovernoratesBanner(onChanged: _loadSupervisors),
        if (_api != null) HeadUnassignedSupervisorsBanner(onAssigned: _loadSupervisors),
        TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: headSupervisorText(context,
                arabic: 'ابحث بالاسم أو رقم المشرف أو القسم أو النطاق',
                english: 'Search by name, ID, department, or location'),
            prefixIcon: const MotionIcon(Icons.search),
            suffixIcon: _searchQuery.isEmpty
                ? null
                : IconButton(
                    tooltip: headSupervisorText(context,
                        arabic: 'مسح البحث', english: 'Clear search'),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: const MotionIcon(Icons.close),
                  ),
            hintStyle: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.cardBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppColors.cardBorder),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ScrollFx(child: HeadSupervisorsFilterBar(
          selected: _filter,
          filters: _filters(context),
          onChanged: (filter) => setState(() => _filter = filter),
        )),
        const SizedBox(height: 12),
        for (final supervisor in supervisors) ...[
          HeadSupervisorCard(
            supervisor: supervisor,
            onComment: () => _messageSupervisor(supervisor),
            onFullRecord: () => _openDetails(supervisor),
            onPermissions: () => _editPermissions(supervisor),
            onDelete: () => _requestDeletion(supervisor),
            onOpen: () => _openDetails(supervisor),
            onToggle: () => _changeStatus(supervisor),
            onTransfer: _api != null && _transferable(supervisor) ? () => _transfer(supervisor) : null,
          ),
          const SizedBox(height: 12),
        ],
        if (supervisors.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
            child: Text(
                headSupervisorText(context, arabic: 'لا توجد بيانات مشرفين لعرضها حالياً.', english: 'No supervisor records to display.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
        ScrollFx(child: const HeadSupervisorsGovernanceNote()),
      ],
    ),
    );
  }
}
