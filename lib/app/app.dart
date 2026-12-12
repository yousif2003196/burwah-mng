import 'package:barwah_app/app/navigation/admin_pin_gate.dart';
import 'package:barwah_app/app/navigation/admin_section_picker.dart';
import 'package:barwah_app/app/navigation/admin_tabs_shell.dart';
import 'package:barwah_app/app/navigation/finance_tabs_shell.dart';
import 'package:barwah_app/app/navigation/head_supervisor_tabs_shell.dart';
import 'package:barwah_app/app/navigation/couriers_supervisor_tabs_shell.dart';
import 'package:barwah_app/app/navigation/traffic_manager_tabs_shell.dart';
import 'package:barwah_app/app/navigation/merchants_tabs_shell.dart';
import 'package:barwah_app/app/navigation/product_supervisor_tabs_shell.dart';
import 'package:barwah_app/app/navigation/products_tabs_shell.dart';
import 'package:barwah_app/app/navigation/services_supervisor_tabs_shell.dart';
import 'package:barwah_app/app/navigation/wasalny_supervisor_tabs_shell.dart';
import 'package:barwah_app/app/navigation/wasalny_rides_tabs_shell.dart';
import 'package:barwah_app/core/auth/account_suspended_dialog.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/localization/app_locale_controller.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_theme.dart';
import 'package:barwah_app/core/theme/app_theme_controller.dart';
import 'package:barwah_app/core/theme/app_theme_switcher.dart';
import 'package:barwah_app/core/widgets/app_launch_splash.dart';
import 'package:barwah_app/core/widgets/app_scroll_behavior.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/auth/domain/entities/app_section.dart';
import 'package:barwah_app/features/auth/domain/entities/user_entity.dart';
import 'package:barwah_app/features/auth/domain/entities/user_role.dart';
import 'package:barwah_app/features/auth/presentation/controllers/auth_cubit.dart';
import 'package:barwah_app/features/auth/presentation/controllers/auth_state.dart';
import 'package:barwah_app/features/auth/presentation/screens/login_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/push/push_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BarwahApp extends StatefulWidget {
  const BarwahApp({super.key});

  @override
  State<BarwahApp> createState() => _BarwahAppState();
}

class _BarwahAppState extends State<BarwahApp> {
  static final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    AuthSession.onExpired = _onSessionExpired;
    // الضغط على إشعار الموبايل بيفتح الشاشة من هنا.
    PushService.instance.navigatorKey = _navigatorKey;
  }

  @override
  void dispose() {
    AuthSession.onExpired = null;
    super.dispose();
  }

  /// The session ended: go back to the login screen with a message instead of
  /// repeated 401 errors.
  void _onSessionExpired() {
    final navigator = _navigatorKey.currentState;
    final context = _navigatorKey.currentContext;
    if (navigator == null || context == null) return;
    context.read<AuthCubit>().logout();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: _buildLogin),
      (_) => false,
    );
    // Suspended by the executive manager: show the suspension message instead
    // of "session expired".
    final suspended = AuthSession.suspendedMessage;
    if (suspended != null) {
      AuthSession.suspendedMessage = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final current = _navigatorKey.currentContext;
        if (current != null) showAccountSuspendedDialog(current, suspended);
      });
      return;
    }
    final revoked = AuthSession.revokedMessage;
    AuthSession.revokedMessage = null;
    ScaffoldMessenger.maybeOf(_navigatorKey.currentContext ?? context)
        ?.showSnackBar(
      SnackBar(
        duration: Duration(seconds: revoked == null ? 4 : 8),
        content: Text(revoked ?? 'انتهت الجلسة، سجّل الدخول مرة أخرى'),
      ),
    );
  }

  /// Section guard: returns the session user when allowed; otherwise handles
  /// the rejection (no session: login screen; role not allowed: a rejection
  /// message).
  UserEntity? _authorize(bool Function(UserEntity user) isAllowed) {
    final context = _navigatorKey.currentContext;
    if (context == null) return null;
    final state = context.read<AuthCubit>().state;
    if (state is! AuthSuccess) {
      _logout();
      return null;
    }
    if (!isAllowed(state.user)) {
      AppSnackBar.showError(
        context,
        AppLocalizations.of(context)!.sectionAccessDenied,
      );
      return null;
    }
    return state.user;
  }

  void _openSection(AppSection section) {
    final user = _authorize((user) => section.isAllowedFor(user.role));
    if (user == null) return;
    _navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => _sectionScreen(section, user)),
    );
  }

  /// The general admin goes straight to his account (no section picker):
  /// after sign-in, and from the "switch section" button of a section opened
  /// with pushReplacement.
  void _openAdminHome() {
    final user = _authorize((user) => user.role == UserRole.admin);
    if (user == null) return;
    _navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => _adminHome(user, requirePin: false),
      ),
    );
  }

  Widget _adminHome(UserEntity user, {required bool requirePin}) {
    return AdminPinGate(
      user: user,
      requirePin: requirePin,
      onLogout: _logout,
      builder: (_) => AdminTabsShell(
        onLogout: _logout,
        onOpenSection: _openSectionForAdmin,
      ),
    );
  }

  /// The admin opens a supervisor section "as the supervisor" on top of his
  /// account; the section's switch button just goes back to the account.
  void _openSectionForAdmin(AppSection section) {
    final user = _authorize(
      (user) => user.role == UserRole.admin && section.isAllowedFor(user.role),
    );
    if (user == null) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => _sectionScreen(
          section,
          user,
          onSwitchSectionOverride: () => navigator.maybePop(),
        ),
      ),
    );
  }

  /// Section picker for accounts that have more than one section (not the
  /// admin anymore: he has his own five-tab account).
  void _openSectionPicker() {
    final user = _authorize((user) =>
        user.role != UserRole.admin &&
        AppSection.allowedFor(user.role).length > 1);
    if (user == null) return;
    _navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => _sectionPicker(user, requirePin: false),
      ),
    );
  }

  Widget _sectionPicker(UserEntity user, {required bool requirePin}) {
    return AdminSectionPicker(
      user: user,
      sections: AppSection.allowedFor(user.role),
      requirePin: requirePin,
      onOpenSection: _openSection,
      onLogout: _logout,
    );
  }

  Widget _sectionScreen(
    AppSection section,
    UserEntity user, {
    VoidCallback? onSwitchSectionOverride,
  }) {
    final onSwitchSection = onSwitchSectionOverride ??
        (user.role == UserRole.admin
            ? _openAdminHome
            : AppSection.allowedFor(user.role).length > 1
                ? _openSectionPicker
                : null);
    return switch (section) {
      AppSection.adminDashboard => _adminHome(user, requirePin: false),
      AppSection.adsReview => ProductSupervisorTabsShell(
          onLogout: _logout,
          onSwitchSection: onSwitchSection,
        ),
      AppSection.merchants => MerchantsTabsShell(
          onLogout: _logout,
          onSwitchSection: onSwitchSection,
        ),
      AppSection.serviceRequests => ServicesSupervisorTabsShell(
          onLogout: _logout,
          onSwitchSection: onSwitchSection,
        ),
      AppSection.usedGoods => WasalnySupervisorTabsShell(
          onLogout: _logout,
          onSwitchSection: onSwitchSection,
        ),
      AppSection.finance => FinanceTabsShell(onLogout: _logout),
      AppSection.headOfSupervisors =>
        HeadSupervisorTabsShell(onLogout: _logout),
      AppSection.couriers => CouriersSupervisorTabsShell(
          onLogout: _logout,
          onSwitchSection: onSwitchSection,
        ),
      AppSection.traffic => TrafficManagerTabsShell(
          onLogout: _logout,
          onSwitchSection: onSwitchSection,
        ),
      AppSection.wasalnyRides => WasalnyRidesTabsShell(
          onLogout: _logout,
          onSwitchSection: onSwitchSection,
        ),
      AppSection.productsUnified => ProductsTabsShell(onLogout: _logout),
    };
  }

  /// First screen when a saved session is restored: the account's section
  /// directly, or the admin account after the second-factor PIN.
  Widget _buildHome(BuildContext context, UserEntity user) {
    if (user.role == UserRole.admin) {
      return _adminHome(user, requirePin: true);
    }
    final sections = AppSection.allowedFor(user.role);
    if (sections.length > 1) return _sectionPicker(user, requirePin: false);
    return _sectionScreen(sections.single, user);
  }

  void _logout() {
    final navigator = _navigatorKey.currentState;
    final context = _navigatorKey.currentContext;
    if (navigator == null || context == null) {
      throw StateError('Cannot log out before the app navigator is ready.');
    }

    context.read<AuthCubit>().logout();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: _buildLogin),
      (_) => false,
    );
  }

  Widget _buildLogin(BuildContext context) {
    return LoginScreen(
      onFinancialLogin: () => _openSection(AppSection.finance),
      onMerchantLogin: () => _openSection(AppSection.merchants),
      // مشرف المنتجات (الجديدة + المستعمل): واجهة واحدة بأي دور من الاتنين.
      onProductLogin: () => _openSection(AppSection.productsUnified),
      onWasalnyRidesLogin: () => _openSection(AppSection.wasalnyRides),
      onWasalnyLogin: () => _openSection(AppSection.productsUnified),
      onServicesLogin: () => _openSection(AppSection.serviceRequests),
      onCouriersLogin: () => _openSection(AppSection.couriers),
      onTrafficLogin: () => _openSection(AppSection.traffic),
      onHeadSupervisorLogin: () => _openSection(AppSection.headOfSupervisors),
      onAdminLogin: _openAdminHome,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [BlocProvider(create: (_) => sl<AuthCubit>())],
      child: AnimatedBuilder(
        animation: Listenable.merge([
          AppLocaleController.instance,
          AppThemeController.instance,
        ]),
        builder: (context, child) {
          return MaterialApp(
            navigatorKey: _navigatorKey,
            onGenerateTitle: (context) => AppLocalizations.of(context)!.appName,
            debugShowCheckedModeBanner: false,
            locale: AppLocaleController.instance.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: AppThemeController.instance.mode,
            themeAnimationDuration: Duration.zero,
            scrollBehavior: const AppScrollBehavior(),
            builder: (context, child) {
              final isArabic = AppLocaleController.instance.isArabic;
              final themeBrightness = Theme.of(context).brightness;
              if (AppColors.brightness != themeBrightness) {
                AppColors.apply(themeBrightness);
              }

              return RepaintBoundary(
                key: appCaptureKey,
                // Animated icons wait until the drag ends.
                child: NotificationListener<ScrollNotification>(
                  onNotification: MotionIcon.onScrollNotification,
                  child: Directionality(
                    textDirection:
                        isArabic ? TextDirection.rtl : TextDirection.ltr,
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              );
            },
            home: _StartupGate(
              restoreSession: () => context.read<AuthCubit>().restoreSession(),
              loginBuilder: _buildLogin,
              homeBuilder: _buildHome,
            ),
          );
        },
      ),
    );
  }
}

class _StartupGate extends StatefulWidget {
  final Future<UserEntity?> Function() restoreSession;
  final WidgetBuilder loginBuilder;
  final Widget Function(BuildContext context, UserEntity user) homeBuilder;

  const _StartupGate({
    required this.restoreSession,
    required this.loginBuilder,
    required this.homeBuilder,
  });

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate>
    with TickerProviderStateMixin {
  bool _showSplash = true;
  bool _covering = false;
  bool _leavingSplash = false;
  UserEntity? _restoredUser;

  /// The saved session is restored during the splash so the section appears
  /// without delay.
  late final Future<UserEntity?> _restoring;

  // The splash waves rise and cover the screen, the next screen (login or the
  // restored session's section) is shown while covered, then the wave fades
  // out.
  late final AnimationController _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  @override
  void initState() {
    super.initState();
    _restoring = _restore();
  }

  Future<UserEntity?> _restore() async {
    try {
      return await widget.restoreSession();
    } on Object catch (error) {
      debugPrint('Session restore failed: $error');
      return null;
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    _fade.dispose();
    super.dispose();
  }

  Future<void> _onSplashAnimationComplete() async {
    if (!mounted || !_showSplash || _leavingSplash) return;
    _leavingSplash = true;
    final animate = !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (animate) {
      setState(() => _covering = true);
      await _rise.forward();
    }
    // If restoring hasn't finished yet, the wave keeps covering the screen
    // until it does.
    final user = await _restoring;
    if (!mounted) return;
    setState(() {
      _restoredUser = user;
      _showSplash = false;
    });
    if (!animate) return;
    // One frame so the next screen is built under the wave before it starts
    // fading.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _fade.forward();
    if (mounted) setState(() => _covering = false);
  }

  @override
  Widget build(BuildContext context) {
    final restoredUser = _restoredUser;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_showSplash)
          AppLaunchSplash(
            key: const ValueKey('splash'),
            onAnimationComplete: _onSplashAnimationComplete,
          )
        else if (restoredUser != null)
          Builder(
            key: const ValueKey('home'),
            builder: (context) => widget.homeBuilder(context, restoredUser),
          )
        else
          Builder(
            key: const ValueKey('login'),
            builder: widget.loginBuilder,
          ),
        if (_covering)
          Positioned.fill(
            child: SplashWaveCover(rise: _rise, fadeOut: _fade),
          ),
      ],
    );
  }
}
