import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/widgets/change_password_dialog.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_activity_log.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_profile/services_profile_identity_card.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_profile/services_profile_parts.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_profile/services_profile_wallet_card.dart';
import 'package:barwah_app/core/widgets/supervisor_scope_card.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/network/service_department.dart';
import 'package:barwah_app/features/supervisor_wallet/presentation/withdraw_requests_screen.dart';

class ServicesSupervisorProfileScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const ServicesSupervisorProfileScreen({super.key, required this.onLogout});

  @override
  State<ServicesSupervisorProfileScreen> createState() =>
      _ServicesSupervisorProfileScreenState();
}

class _ServicesSupervisorProfileScreenState
    extends State<ServicesSupervisorProfileScreen> {

  String? _savedName;
  String? _savedPhone;
  String? _savedCoverage;
  Object? _profileLoadError;

  // Real figures from the server (after sign-in).
  Map<String, dynamic>? _overview;
  String? _remoteName;
  String? _remoteRegion;
  double? _balance;
  double? _dues;
  Map<String, dynamic>? _settings;
  Map<String, dynamic>? _report;
  List<ServicesActivityEntry> _mine = const [];

  @override
  void initState() {
    super.initState();
    _loadSavedProfile();
    _loadRemote();
  }

  Future<void> _loadRemote() async {
    if (!AuthSession.isSignedIn) return;
    final results = await Future.wait<Object?>([
      servicesProfileGetData(ApiEndpoints.serviceProfileOverview),
      servicesProfileGetData(ApiEndpoints.serviceAccountSettings),
      // The account's server wallet (withdrawals are deducted from it).
      servicesProfileGetData(ApiEndpoints.walletSummary, unwrapped: true),
      ServicesActivityLog.fetchRemote(mine: true, pageSize: 5)
          .then<Object?>((v) => v)
          .catchError((Object _) => const <ServicesActivityEntry>[]),
      // My personal average: from opening an item to my decision.
      servicesProfileGetData('${ApiEndpoints.serviceReports}?period=month'),
    ]);
    if (!mounted) return;
    final settings = results[1] as Map<String, dynamic>?;
    final wallet = results[2] as Map<String, dynamic>?;
    final name = '${settings?['fullName'] ?? ''}'.trim();
    final region = '${settings?['region'] ?? ''}'.trim();
    setState(() {
      _overview = results[0] as Map<String, dynamic>?;
      _remoteName = name.isEmpty ? null : name;
      _remoteRegion = region.isEmpty ? null : region;
      _balance = (wallet?['balance'] as num?)?.toDouble();
      _dues = (wallet?['totalDues'] as num?)?.toDouble();
      _mine = results[3] as List<ServicesActivityEntry>;
      _settings = settings;
      _report = results[4] as Map<String, dynamic>?;
    });
  }

  /// A text value from the server account data (null when empty).
  String? _setting(String key) {
    final t = '${_settings?[key] ?? ''}'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  bool get _available => _settings?['isAvailableForFieldWork'] != false;
  bool get _pushEnabled => _settings?['pushNotificationsEnabled'] != false;
  bool _savingPush = false;

  /// Turns the account's notifications on or off on the server.
  Future<void> _togglePush(bool value) async {
    if (_savingPush) return;
    final previous = _settings;
    setState(() {
      _savingPush = true;
      _settings = {...?_settings, 'pushNotificationsEnabled': value};
    });
    try {
      await sl<ApiConsumer>(instanceName: 'berwah')
          .dio
          .patch<Object>(ApiEndpoints.accountUpdatePreferences, data: {'pushNotificationsEnabled': value});
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(value ? 'الإشعارات اتفعّلت' : 'الإشعارات اتوقفت')));
    } on Object {
      if (!mounted) return;
      setState(() => _settings = previous);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('تعذر تحديث الإشعارات، حاول تاني')));
    }
    if (mounted) setState(() => _savingPush = false);
  }

  String _metric(String key, {String suffix = ''}) {
    final v = _overview?[key];
    if (v is! num) return '—';
    final text = v.truncateToDouble() == v ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return '$text$suffix';
  }

  Widget _buildSecurityCard(bool isAr) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          final changed = await showChangePasswordDialog(context, arabic: isAr);
          if (changed && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(isAr ? 'تم تغيير كلمة المرور' : 'Password changed')),
            );
          }
        },
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: servicesProfileCardDecoration(),
          child: Row(
            children: [
              MotionIcon(Icons.lock_outline, color: AppColors.ink, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isAr ? 'تغيير كلمة المرور' : 'Change password',
                  style: TextStyle(color: AppColors.ink, fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
              Icon(isAr ? Icons.chevron_left : Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadSavedProfile() async {
    // Real account: data comes from the server only (no copy saved on the
    // device).
    if (AuthSession.isSignedIn) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(servicesProfileAccountStorageKey);
      final profile = encoded == null
          ? <String, dynamic>{}
          : jsonDecode(encoded) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _savedName = profile['name'] as String?;
        _savedPhone = profile['phone'] as String?;
        _savedCoverage = profile['coverage'] as String?;
        _profileLoadError = null;
      });
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'services supervisor profile',
          context: ErrorDescription('while loading saved profile details'),
        ),
      );
      if (!mounted) return;
      setState(() => _profileLoadError = error);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.servicesProfileLoadError,
            ),
          ),
        );
    }
  }
  /// بيانات الحساب من السيرفر (عرض فقط).

  Future<void> _openAccountSettings(AppLocalizations l10n) async {
    _showAccountInfo();
  }

  String _myAverage() {
    final v = _report?['myAverageReviewMinutes'];
    if (v is! num) return '—';
    return v < 10 ? v.toStringAsFixed(1) : v.round().toString();
  }

  /// Account data from the server, for display only (edits are done by the head
  /// of supervisors/management).
  void _showAccountInfo() {
    final s = _settings ?? const <String, dynamic>{};
    String text(Object? v) {
      final t = '${v ?? ''}'.trim();
      return t.isEmpty || t == 'null' ? '—' : t;
    }
    final rows = <(IconData, String, String)>[
      (Icons.person_outline, 'الاسم', text(s['fullName'] ?? AuthSession.name)),
      (Icons.badge_outlined, 'المسمّى', text(s['roleTitle'])),
      (Icons.tag, 'كود الحساب', text(s['code'])),
      (Icons.phone_outlined, 'الموبايل', text(s['phone'])),
      (Icons.alternate_email, 'البريد الإلكتروني', text(s['email'])),
      (Icons.place_outlined, 'المنطقة', text(s['region'])),
      (Icons.engineering_outlined, 'متاح للعمل الميداني',
          s['isAvailableForFieldWork'] == false ? 'لا' : 'نعم'),
      (Icons.task_alt, 'قراراتي على الخدمات', text(s['completedTasksCount'])),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بيانات الحساب',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 4),
                Text('للعرض بس — لو فيه تعديل كلّم ${SupervisorScope.targetAr}.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Icon(r.$1, size: 18, color: AppColors.textSecondary),
                      const SizedBox(width: 10),
                      Text(r.$2, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      const Spacer(),
                      Flexible(
                        child: Text(r.$3,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// My permissions as set by the executive manager (from the server).
  Future<void> _showMyAccess() async {
    Map<String, dynamic>? data;
    String? error;
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(ApiEndpoints.adMyAccess);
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
            Icon(allowed ? Icons.check_circle_outline : Icons.block,
                size: 18, color: allowed ? AppColors.successDark : AppColors.dangerDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text('$text: ${allowed ? 'مسموح' : 'موقوف من ${SupervisorScope.targetAr}'}',
                  style: TextStyle(fontSize: 13, color: AppColors.ink)),
            ),
          ]),
        );
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('صلاحياتي',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 10),
                if (error != null)
                  Text(error, style: TextStyle(color: AppColors.dangerDark))
                else if (data != null) ...[
                  line(data['canReviewAds'] != false, 'مراجعة طلبات الخدمة (اعتماد/رفض/تعديل/إعادة إسناد)'),
                  line(data['canHideAds'] != false, 'تعليق الطلبات وإيقاف مقدمي الخدمة'),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: BrandRefreshIndicator(
        onRefresh: _loadRemote,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
        children: [
          ScrollFx(child: ServicesProfileIdentityCard(l10n: l10n, setting: _setting, remoteName: _remoteName, savedName: _savedName, remoteRegion: _remoteRegion, savedCoverage: _savedCoverage, savedPhone: _savedPhone, available: _available, hostContext: context)),
          const SupervisorScopeCard(margin: EdgeInsets.only(top: 14)),
          if (_profileLoadError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.servicesProfileLoadError,
                style: TextStyle(
                  color: AppColors.danger,
                  fontSize: 11,
                ),
              ),
            ),
          const SizedBox(height: 14),
          ScrollFx(child: ServicesProfileMetrics(l10n: l10n, metric: _metric, myAverage: _myAverage, report: _report, hostContext: context)),
          const SizedBox(height: 14),
          ScrollFx(child: ServicesProfileWalletCard(l10n: l10n, balance: _balance, dues: _dues, hostContext: context)),
          // مشرف وصلني: نسبته من مشاوير وصلني والمطار والسحب منها (زي ما كانت في حسابه).
          if (ServiceDepartment.isRides &&
              AuthSession.backendRole == 'SupervisorForWasalny' &&
              context.can(Permission.withdraw)) ...[
            const SizedBox(height: 14),
            const SupervisorWalletCard(),
          ],
          const SizedBox(height: 22),
          Text(
            l10n.servicesProfileAdministrationTitle,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          ScrollFx(child: ServicesProfileAdministrationCard(l10n: l10n, openAccountSettings: _openAccountSettings, showMyAccess: _showMyAccess, pushEnabled: _pushEnabled, settings: _settings, savingPush: _savingPush, togglePush: _togglePush, hostContext: context)),
          if (AuthSession.isSignedIn) ...[
            if (_mine.isNotEmpty) ...[
              const SizedBox(height: 14),
              ScrollFx(child: ServicesProfileMyActivity(isAr: isArabic, mine: _mine)),
            ],
            const SizedBox(height: 14),
            ScrollFx(child: _buildSecurityCard(isArabic)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _confirmLogout,
              icon: const MotionIcon(Icons.logout, size: 19),
              label: Text(l10n.servicesProfileLogout),
              style: FilledButton.styleFrom(
                foregroundColor: AppColors.dangerDark,
                backgroundColor: AppColors.dangerBorder,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            ServiceDepartment.isRides
                ? (isArabic ? 'بوابة إدارة وصلني والمطار · برواح' : 'Wasalny & airport portal · Berwah')
                : (isArabic ? 'بوابة إدارة الخدمات · برواح' : 'Services management portal · Berwah'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 9,
              height: 1.5,
            ),
          ),
        ],
      )),
    );
  }

  Future<void> _confirmLogout() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmMessage),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.logoutCancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.logoutConfirm)),
        ],
      ),
    );
    if (confirmed == true && mounted) widget.onLogout();
  }
}
