import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:dio/dio.dart' show DioException;
import 'package:barwah_app/features/products/data/datasources/product_supervisor_audit_api_data_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/features/products/domain/entities/product_report.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_report_cubit.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_report_state.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/domain/repositories/product_supervisor_audit_repository.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_metrics.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_my_activity.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_operations_card.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_parts.dart';
import 'package:barwah_app/features/products/presentation/widgets/supervisor_profile/supervisor_profile_profile_card.dart';

class ProductSupervisorProfileScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final List<Widget> additionalOperations;
  final String auditActionKeyPrefix;
  final bool showGenericComplaintsShortcut;
  final String conversationsAccountId;

  const ProductSupervisorProfileScreen({
    super.key,
    required this.onLogout,
    this.additionalOperations = const [],
    this.auditActionKeyPrefix = '',
    this.showGenericComplaintsShortcut = true,
    this.conversationsAccountId = 'products',
  });

  @override
  State<ProductSupervisorProfileScreen> createState() =>
      _ProductSupervisorProfileScreenState();
}

class _ProductSupervisorProfileScreenState
    extends State<ProductSupervisorProfileScreen> {
  bool _fieldAvailability = true;
  bool _urgentNotifications = true;

  void _setFieldAvailability(bool enabled) => _fieldAvailability = enabled;
  void _setUrgentNotifications(bool enabled) => _urgentNotifications = enabled;
  bool _preferencesLoaded = false;
  bool _isSavingPreference = false;
  Object? _preferencesLoadError;

  // Real data from the server (the last 30 days report).
  ProductReport? _report;
  ProductReportCubit? _reportCubit;
  bool _reportLoading = false;

  // The supervisor's own latest actions from the oversight log (products
  // supervisor only).
  List<ProductSupervisorAuditEntry> _myActivity = const [];
  bool _activityLoading = false;
  bool _activityFailed = false;
  bool get _isWasalny => widget.auditActionKeyPrefix.startsWith('wasalny_');
  bool get _showActivity =>
      supervisorProfileRemote && (widget.auditActionKeyPrefix.isEmpty || _isWasalny);

  // Wasalny supervisor indicators from the server (profile-overview).
  Map<String, dynamic>? _usedOverview;

  // Last password change (from the account settings).
  String? _passwordChangedText;
  bool _reportFailed = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    if (supervisorProfileRemote) {
      if (_isWasalny) {
        _loadUsedOverview();
      } else {
        _reportCubit = sl<ProductReportCubit>();
        _loadReport();
      }
      if (_showActivity) _loadMyActivity();
      _loadPasswordInfo();
    }
  }

  @override
  void dispose() {
    _reportCubit?.close();
    super.dispose();
  }

  Future<void> _loadPasswordInfo() async {
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.accountSettings);
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final text = data is Map ? data['lastPasswordChangeText'] : null;
      if (text is String && mounted) setState(() => _passwordChangedText = text);
    } on Object {
      // Secondary information: hidden if it fails.
    }
  }

  Future<void> _changePassword() async {
    final ar = AppLocalizations.of(context)!.localeName.startsWith('ar');
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    String? error;
    var saving = false;
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> submit() async {
            if (current.text.isEmpty || next.text.isEmpty) {
              setDialogState(() => error = ar ? 'املأ كل الحقول' : 'Fill all fields');
              return;
            }
            if (next.text != confirm.text) {
              setDialogState(() => error = ar ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match');
              return;
            }
            if (next.text == current.text) {
              setDialogState(() => error = ar
                  ? 'كلمة المرور الجديدة يجب أن تختلف عن الحالية'
                  : 'New password must differ from the current one');
              return;
            }
            setDialogState(() {
              saving = true;
              error = null;
            });
            try {
              await sl<ApiConsumer>(instanceName: 'berwah').post<Object>(
                ApiEndpoints.accountChangePassword,
                data: {
                  'currentPassword': current.text,
                  'newPassword': next.text,
                  'confirmPassword': confirm.text,
                },
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } on DioException catch (e) {
              final data = e.response?.data;
              final message = data is Map ? '${data['message'] ?? ''}' : '';
              setDialogState(() {
                saving = false;
                error = message.isEmpty
                    ? (ar ? 'تعذر تغيير كلمة المرور' : 'Could not change the password')
                    : message;
              });
            }
          }

          return AlertDialog(
            title: Text(ar ? 'تغيير كلمة المرور' : 'Change password'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: current,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: ar ? 'كلمة المرور الحالية' : 'Current password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: next,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: ar ? 'كلمة المرور الجديدة' : 'New password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirm,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: ar ? 'تأكيد كلمة المرور' : 'Confirm password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!,
                        style: TextStyle(color: AppColors.danger, fontSize: 12)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext, false),
                child: Text(ar ? 'إلغاء' : 'Cancel'),
              ),
              FilledButton(
                onPressed: saving ? null : submit,
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(ar ? 'حفظ' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
    current.dispose();
    next.dispose();
    confirm.dispose();
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ar ? 'تم تغيير كلمة المرور' : 'Password changed')),
      );
      _loadPasswordInfo();
    }
  }

  Future<void> _loadMyActivity() async {
    setState(() {
      _activityLoading = true;
      _activityFailed = false;
    });
    try {
      final entries = await ProductSupervisorAuditApiDataSource.fetch(
        sl<ApiConsumer>(instanceName: 'berwah'),
        mine: true,
        pageSize: 5,
        path: _isWasalny ? ApiEndpoints.usedAuditLog : ApiEndpoints.adAuditLog,
      );
      if (!mounted) return;
      setState(() {
        _myActivity = entries;
        _activityLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _activityLoading = false;
        _activityFailed = true;
      });
    }
  }

  Future<void> _loadUsedOverview() async {
    setState(() {
      _reportLoading = true;
      _reportFailed = false;
    });
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.usedProfileOverview);
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map<String, dynamic>) throw const FormatException('overview');
      if (!mounted) return;
      setState(() {
        _usedOverview = data;
        _reportLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _reportLoading = false;
        _reportFailed = true;
      });
    }
  }

  Future<void> _loadReport() async {
    final cubit = _reportCubit;
    if (cubit == null) return;
    setState(() {
      _reportLoading = true;
      _reportFailed = false;
    });
    await cubit.load('month');
    if (!mounted) return;
    final state = cubit.state;
    setState(() {
      _reportLoading = false;
      if (state is ProductReportLoaded) {
        _report = state.report;
      } else {
        _reportFailed = true;
      }
    });
  }

  String _preferenceKey(String name) =>
      'product_supervisor_profile_preferences_v1_'
      '${widget.auditActionKeyPrefix}$name';

  Future<void> _loadPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final fieldAvailability =
          preferences.getBool(_preferenceKey('fieldAvailability')) ?? true;
      final urgentNotifications =
          preferences.getBool(_preferenceKey('urgentNotifications')) ?? true;
      if (!mounted) return;
      setState(() {
        _fieldAvailability = fieldAvailability;
        _urgentNotifications = urgentNotifications;
        _preferencesLoaded = true;
        _preferencesLoadError = null;
      });
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'product supervisor profile',
          context: ErrorDescription('while loading local profile preferences'),
        ),
      );
      if (!mounted) return;
      setState(() => _preferencesLoadError = error);
    }
  }

  void _openPage(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  Future<void> _updateAuditedPreference({
    required bool value,
    required String actionKey,
    required String subject,
    required String details,
    required String preferenceKey,
    required ValueChanged<bool> updateValue,
  }) async {
    if (!_preferencesLoaded || _isSavingPreference) return;
    setState(() => _isSavingPreference = true);
    SharedPreferences? preferences;
    bool? previousValue;
    var preferenceSaved = false;
    try {
      preferences = await SharedPreferences.getInstance();
      final key = _preferenceKey(preferenceKey);
      previousValue = preferences.getBool(key);
      preferenceSaved = await preferences.setBool(key, value);
      if (!preferenceSaved) {
        throw StateError('Could not save the profile preference locally.');
      }
      await sl<ProductSupervisorAuditRepository>().recordEntry(
        ProductSupervisorAuditEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          actionKey: '${widget.auditActionKeyPrefix}$actionKey',
          subject: subject,
          details: details,
          occurredAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      setState(() {
        updateValue(value);
        _isSavingPreference = false;
      });
    } catch (error, stackTrace) {
      if (preferenceSaved && preferences != null) {
        try {
          final key = _preferenceKey(preferenceKey);
          final restored = previousValue == null
              ? await preferences.remove(key)
              : await preferences.setBool(key, previousValue);
          if (!restored) {
            throw StateError('Could not restore the saved profile preference.');
          }
        } on Object catch (rollbackError, rollbackStackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: rollbackError,
              stack: rollbackStackTrace,
              library: 'product supervisor profile',
              context: ErrorDescription(
                'while restoring a profile preference after an audit failure',
              ),
            ),
          );
        }
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'product supervisor profile',
          context: ErrorDescription('while recording a profile setting change'),
        ),
      );
      if (!mounted) return;
      setState(() => _isSavingPreference = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.productAuditSaveError),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        body: BrandRefreshIndicator(
          onRefresh: () async {
    if (!supervisorProfileRemote) return;
    if (_isWasalny) {
      await _loadUsedOverview();
    } else {
      await _loadReport();
    }
    if (_showActivity) await _loadMyActivity();
  },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          children: [
            ScrollFx(child: SupervisorProfileProfileCard(l10n: l10n, fieldAvailability: _fieldAvailability, preferencesLoaded: _preferencesLoaded, preferencesLoadError: _preferencesLoadError, isSavingPreference: _isSavingPreference, updateAuditedPreference: _updateAuditedPreference, setFieldAvailability: _setFieldAvailability)),
            const SizedBox(height: 18),
            ScrollFx(child: supervisorProfileSectionHeading(
              l10n.productProfileMetricsTitle,
              Icons.analytics_outlined,
              trailing:
                  supervisorProfileRemote ? 'آخر 30 يومًا' : l10n.productProfileLastUpdated,
            )),
            const SizedBox(height: 8),
            ScrollFx(child: SupervisorProfileMetrics(l10n: l10n, isWasalny: _isWasalny, usedOverview: _usedOverview, reportLoading: _reportLoading, loadUsedOverview: _loadUsedOverview, reportFailed: _reportFailed, report: _report, loadReport: _loadReport, hostContext: context)),
            const SizedBox(height: 18),
            if (_showActivity) ...[
              ScrollFx(child: supervisorProfileSectionHeading(
                'نشاطي الأخير',
                Icons.history,
              )),
              const SizedBox(height: 8),
              ScrollFx(child: SupervisorProfileMyActivity(l10n: l10n, activityLoading: _activityLoading, myActivity: _myActivity, activityFailed: _activityFailed, loadMyActivity: _loadMyActivity, openPage: _openPage, isWasalny: _isWasalny)),
              const SizedBox(height: 18),
            ],
            ScrollFx(child: supervisorProfileSectionHeading(
              l10n.productProfileDocumentsTitle,
              Icons.folder_open_outlined,
            )),
            const SizedBox(height: 8),
            ScrollFx(child: SupervisorProfileDocuments(l10n: l10n, showMyAccess: _showMyAccess, showInformation: _showInformation)),
            const SizedBox(height: 18),
            ScrollFx(child: supervisorProfileSectionHeading(
              l10n.productProfileWalletTitle,
              Icons.account_balance_wallet_outlined,
              trailing: l10n.productProfileJustUpdated,
            )),
            const SizedBox(height: 8),
            ScrollFx(child: SupervisorProfileWalletCard(l10n: l10n, openPage: _openPage, auditActionKeyPrefix: widget.auditActionKeyPrefix)),
            const SizedBox(height: 18),
            ScrollFx(child: supervisorProfileSectionHeading(
              l10n.productProfileOperationsTitle,
              Icons.tune,
            )),
            const SizedBox(height: 8),
            ScrollFx(child: SupervisorProfileOperationsCard(l10n: l10n, urgentNotifications: _urgentNotifications, preferencesLoaded: _preferencesLoaded, preferencesLoadError: _preferencesLoadError, isSavingPreference: _isSavingPreference, updateAuditedPreference: _updateAuditedPreference, setUrgentNotifications: _setUrgentNotifications, openPage: _openPage, auditActionKeyPrefix: widget.auditActionKeyPrefix, isWasalny: _isWasalny, showGenericComplaintsShortcut: widget.showGenericComplaintsShortcut, conversationsAccountId: widget.conversationsAccountId, additionalOperations: widget.additionalOperations)),
            ScrollFx(child: Padding(
              padding: const EdgeInsetsDirectional.only(top: 7),
              child: Text(
                l10n.productProfilePreferenceLocalOnlyNotice,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            )),
            if (_preferencesLoadError != null)
              TextButton.icon(
                onPressed: _loadPreferences,
                icon: const MotionIcon(Icons.refresh),
                label: Text(l10n.productProfilePreferenceLoadError),
              ),
            if (supervisorProfileRemote) ...[
              const SizedBox(height: 18),
              ScrollFx(child: supervisorProfileSectionHeading(
                l10n.localeName.startsWith('ar') ? 'الأمان' : 'Security',
                Icons.shield_outlined,
              )),
              const SizedBox(height: 8),
              ScrollFx(child: SupervisorProfileSecurityCard(l10n: l10n, changePassword: _changePassword, passwordChangedText: _passwordChangedText)),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _confirmLogout,
                icon: const MotionIcon(Icons.logout, size: 19),
                label: Text(l10n.productProfileEndSession),
                style: FilledButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  backgroundColor: AppColors.dangerBorder,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Column(
                children: [
                  Text(
                    l10n.productProfileFooter,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.productProfileBuild,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ],
        )),
      ),
    );
  }

  /// My real permissions as set by the head of supervisors (`GET my-access`).
  Future<void> _showMyAccess(AppLocalizations l10n) async {
    Map<String, dynamic>? data;
    String? error;
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.adMyAccess);
      final body = response.data;
      final raw = body is Map ? body['data'] : null;
      if (raw is Map) data = Map<String, dynamic>.from(raw);
    } on DioException {
      error = 'تعذر تحميل صلاحياتك. حاول تاني.';
    }
    if (!mounted) return;
    Widget line(bool allowed, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            MotionIcon(allowed ? Icons.check_circle_outline : Icons.block,
                size: 18, color: allowed ? AppColors.successDark : AppColors.dangerDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text('$text: ${allowed ? 'مسموح' : 'موقوف من رئيس المشرفين'}',
                  style: TextStyle(fontSize: 13, color: AppColors.ink)),
            ),
          ]),
        );
    final scope = data == null
        ? ''
        : ['${data['governorate'] ?? ''}', '${data['city'] ?? ''}']
            .where((p) => p.trim().isNotEmpty && p != 'null')
            .join(' • ');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.productProfileAuthorization),
        content: error != null || data == null
            ? Text(error ?? 'تعذر تحميل صلاحياتك.')
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  line(data['canReviewAds'] == true, 'مراجعة الإعلانات (قبول / رفض / تعديل)'),
                  line(data['canHideAds'] == true, 'إخفاء وتعليق الإعلانات'),
                  if (scope.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('نطاق الإشراف: $scope',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('حسنًا'),
          ),
        ],
      ),
    );
  }

  Future<void> _showInformation(
    String title,
    String message,
    AppLocalizations l10n,
  ) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.productCancelAction),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final l10n = AppLocalizations.of(context)!;
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.logoutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: Text(l10n.logoutConfirm),
          ),
        ],
      ),
    );
    if (shouldLogout == true && mounted) widget.onLogout();
  }
}
