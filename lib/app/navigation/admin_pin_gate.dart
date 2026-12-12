import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_security_store.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_pin_dialog.dart';
import 'package:barwah_app/features/auth/domain/entities/user_entity.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

/// Entry to the general admin account (replaces the section picker for the
/// admin). When a saved session is restored ([requirePin]) the second-factor
/// PIN is asked first and the account stays hidden until it passes; a failure
/// ends the session, as on the login screen. Same logic the section picker
/// used.
class AdminPinGate extends StatefulWidget {
  const AdminPinGate({
    super.key,
    required this.user,
    required this.onLogout,
    required this.builder,
    this.requirePin = false,
  });

  final UserEntity user;
  final VoidCallback onLogout;
  final WidgetBuilder builder;
  final bool requirePin;

  @override
  State<AdminPinGate> createState() => _AdminPinGateState();
}

class _AdminPinGateState extends State<AdminPinGate> {
  late bool _unlocked = !widget.requirePin;

  @override
  void initState() {
    super.initState();
    if (!_unlocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _confirmPin());
    }
  }

  Future<void> _confirmPin() async {
    var passed = false;
    try {
      passed = await confirmAdminPin(
        context,
        email: widget.user.email,
        reasonAr: 'أدخل رمز التحقق الثاني لمتابعة جلستك.',
        reasonEn: 'Enter your second-factor PIN to continue your session.',
      );
      await AdminSecurityStore().recordAttempt(
        widget.user.email,
        success: passed,
        note: passed ? 'session_restore_ok' : 'pin_failed',
      );
    } catch (error, stackTrace) {
      passed = false;
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'admin 2FA session restore',
      ));
    }
    if (!mounted) return;
    if (passed) {
      setState(() => _unlocked = true);
      return;
    }
    AppSnackBar.showError(
      context,
      AppLocalizations.of(context)!.sessionPinFailed,
    );
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.builder(context);
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MotionIcon(
              Icons.lock_outline_rounded,
              size: 40,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.sessionPinWaiting,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
