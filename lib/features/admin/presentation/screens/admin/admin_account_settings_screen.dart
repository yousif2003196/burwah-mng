import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/security/admin_action_guard.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/admin/data/admin_account_api.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_account_dialogs.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_backup_screen.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/finance/presentation/screens/admin_finance_controls.dart' show AdminFinanceSettingsScreen;
import 'package:barwah_app/features/admin/data/datasources/admin_security_store.dart';
import 'package:barwah_app/features/admin/domain/entities/admin_login_attempt.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_pin_dialog.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// Admin account settings: the signed-in account (from the server session),
/// email + password + PIN + 2FA (all on the server), idle sign-out (this
/// device), and the
/// real payment setup (Paymob card status + finance transfer methods).
class AdminAccountSettingsScreen extends StatefulWidget {
  const AdminAccountSettingsScreen({super.key});

  @override
  State<AdminAccountSettingsScreen> createState() =>
      _AdminAccountSettingsScreenState();
}

class _AdminAccountSettingsScreenState
    extends State<AdminAccountSettingsScreen> {
  final _security = AdminSecurityStore();
  bool _twoFactor = true;
  /// The server has no PIN for this account yet (null while loading / offline).
  bool? _noServerPin;
  String? _pinError;
  int _idleMinutes = 10;
  List<AdminLoginAttempt> _log = const [];
  final _platform = AdminPlatformApi(sl<OpsApi>());
  /// Paymob card payments status from the server; null while loading.
  PlatformJson? _paymob;
  String? _paymentsError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final idle = await _security.idleMinutes();
      final log = await _security.getLog();
      if (!mounted) return;
      setState(() {
        _idleMinutes = idle;
        _log = log;
      });
    } catch (_) {
      // Keep the defaults if reading fails.
    }
    try {
      final status = await sl<AdminAccountApi>().pinStatus();
      if (!mounted) return;
      setState(() {
        _twoFactor = status.twoFactorEnabled;
        _noServerPin = !status.hasPin;
        _pinError = null;
      });
    } on AdminAccountException catch (error) {
      if (!mounted) return;
      setState(() {
        _noServerPin = null;
        _pinError = error.message;
      });
    }
    final payments = await _platform.paymentsStatus();
    if (!mounted) return;
    payments.fold(
      (f) => setState(() => _paymentsError = f.message),
      (d) => setState(() {
        _paymentsError = null;
        _paymob = d.obj('paymob');
      }),
    );
  }

  Future<void> _guarded(Future<void> Function() action) async {
    try {
      await action();
      await _load();
    } catch (_) {
      if (!mounted) return;
      AppSnackBar.showError(
        context,
        adminText(context,
            ar: 'تعذر حفظ التغيير. حاول مرة أخرى.',
            en: 'Could not save the change. Try again.'),
      );
    }
  }

  /// The sign-in password, on the server. Signs out everywhere on success.
  Future<void> _changePassword() => showAdminChangePasswordDialog(context);

  /// The sign-in email, on the server. Signs out everywhere on success.
  Future<void> _changeEmail() => showAdminChangeEmailDialog(context);

  /// The second-factor PIN lives on the server: first time it is saved with
  /// the account password, after that changed with the old PIN (or password).
  Future<void> _changePin() async {
    final guarded = await confirmAdminAction(context, reason: 'أكّد هويتك عشان تغيّر رمز PIN');
    if (!guarded || !mounted) return;
    final saved = _noServerPin == true
        ? await showSetServerPinDialog(context)
        : await showChangeServerPinDialog(context);
    if (!mounted) return;
    if (saved) {
      AppSnackBar.showSuccess(
          context, adminText(context, ar: 'تم حفظ رمز PIN على السيرفر', en: 'PIN saved on the server'));
    }
    await _load();
  }

  Future<void> _toggleTwoFactor(bool enable) async {
    if (_noServerPin != false) {
      AppSnackBar.showError(
        context,
        _pinError ??
            adminText(context,
                ar: 'احفظ رمز PIN على السيرفر الأول', en: 'Save your PIN on the server first'),
      );
      return;
    }
    final guarded = await confirmAdminAction(context, reason: 'أكّد هويتك عشان تغيّر التحقق بخطوتين');
    if (!guarded || !mounted) return;
    final changed = await showServerTwoFactorDialog(context, enable: enable);
    if (changed) await _load();
  }

  String _stamp(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0.5,
        title: Text(
          adminText(context, ar: 'إعدادات الحساب والدفع', en: 'Account & payment settings'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: AdminPage(
        children: [
          AdminSectionTitle(
            icon: Icons.person_outline,
            title: adminText(context, ar: 'الحساب الشخصي', en: 'Personal account'),
          ),
          AdminCard(
            child: Column(
              children: [
                _row(adminText(context, ar: 'الاسم', en: 'Name'),
                    AuthSession.name.trim().isNotEmpty
                        ? AuthSession.name.trim()
                        : adminText(context, ar: 'الأدمن العام', en: 'General Admin')),
                const Divider(height: 18),
                _row(adminText(context, ar: 'البريد', en: 'Email'),
                    AuthSession.email.trim().isNotEmpty ? AuthSession.email.trim() : '—',
                    ltr: true),
                const Divider(height: 18),
                _row(adminText(context, ar: 'الدور', en: 'Role'),
                    adminText(context, ar: 'الأدمن العام', en: 'General admin')),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: AdminPrimaryButton(
                    label: adminText(context, ar: 'تغيير البريد الإلكتروني', en: 'Change email'),
                    outlined: true,
                    onPressed: _changeEmail,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: AdminPrimaryButton(
                    label: adminText(context, ar: 'تغيير كلمة المرور', en: 'Change password'),
                    outlined: true,
                    onPressed: _changePassword,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: AdminPrimaryButton(
                    label: adminText(context,
                        ar: _noServerPin == true ? 'احفظ رمز PIN على السيرفر' : 'تغيير رمز PIN',
                        en: _noServerPin == true ? 'Save PIN on the server' : 'Change PIN'),
                    outlined: true,
                    onPressed: _changePin,
                  ),
                ),
              ],
            ),
          ),
          AdminSectionTitle(
            icon: Icons.security_outlined,
            title: adminText(context, ar: 'الأمان', en: 'Security'),
          ),
          AdminCard(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(
              children: [
                if (_noServerPin == true || _pinError != null)
                  ListTile(
                    dense: true,
                    leading: MotionIcon(Icons.warning_amber_rounded,
                        color: AppColors.danger),
                    title: Text(
                      _pinError ??
                          adminText(context,
                              ar: 'لسه محفظتش رمز PIN على السيرفر. احفظه دلوقتي.',
                              en: 'No PIN saved on the server yet. Save it now.'),
                      style: TextStyle(fontSize: 12, color: AppColors.danger),
                    ),
                  ),
                SwitchListTile(
                  dense: true,
                  value: _twoFactor,
                  activeThumbColor: AppColors.success,
                  onChanged: _toggleTwoFactor,
                  title: Text(
                    adminText(context, ar: 'التحقق بخطوتين (2FA)', en: 'Two-factor (2FA)'),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  title: Text(
                    adminText(context,
                        ar: 'الخروج التلقائي عند الخمول', en: 'Auto sign-out when idle'),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  trailing: DropdownButton<int>(
                    value: const [5, 10, 15, 30, 60].contains(_idleMinutes)
                        ? _idleMinutes
                        : 10,
                    items: [
                      for (final m in const [5, 10, 15, 30, 60])
                        DropdownMenuItem(
                          value: m,
                          child: Text(adminText(context, ar: '$m دقيقة', en: '$m min')),
                        ),
                    ],
                    onChanged: (m) async {
                      if (m == null) return;
                      if (!await confirmAdminAction(context)) return;
                      await _guarded(() => _security.setIdleMinutes(m));
                    },
                  ),
                ),
              ],
            ),
          ),
          AdminSectionTitle(
            icon: Icons.history,
            title: adminText(context, ar: 'آخر محاولات الدخول على الجهاز ده', en: 'Recent sign-ins on this device'),
          ),
          AdminCard(
            child: _log.isEmpty
                ? Text(adminText(context, ar: 'لا توجد محاولات مسجلة', en: 'No attempts logged'),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
                : Column(
                    children: [
                      for (final a in _log.take(8))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              MotionIcon(
                                a.success ? Icons.check_circle : Icons.cancel,
                                size: 16,
                                color: a.success ? AppColors.successDark : AppColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(a.note, style: const TextStyle(fontSize: 12)),
                              ),
                              Text(_stamp(a.at),
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                      fontSize: 11, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          AdminListRow(
            icon: Icons.shield_outlined,
            color: AppColors.danger,
            title: adminText(context, ar: 'محاولات الدخول على السيرفر', en: 'Server sign-in attempts'),
            subtitle: adminText(context,
                ar: 'كل الحسابات: المحظور وفك الحظر والجلسات الشغالة', en: 'All accounts: locked keys, unlock and active sessions'),
            onTap: () => pushAdminPage(context, const PuseBackupScreen()),
          ),
          AdminSectionTitle(
            icon: Icons.credit_card_outlined,
            title: adminText(context, ar: 'الدفع الإلكتروني', en: 'Online payments'),
          ),
          _paymobCard(),
          const SizedBox(height: 8),
          AdminListRow(
            icon: Icons.account_balance_wallet_outlined,
            color: AppColors.successDark,
            title: adminText(context, ar: 'طرق التحويل (شحن وسحب المحفظة)', en: 'Transfer methods (wallet top-up & withdrawal)'),
            subtitle: adminText(context,
                ar: 'فودافون كاش، إنستاباي، تحويل بنكي... الأرقام اللي بتظهر لليوزر',
                en: 'Vodafone Cash, InstaPay, bank... the numbers users see'),
            onTap: () => pushAdminPage(context, const AdminFinanceSettingsScreen()),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v, {bool ltr = false}) {
    return Row(
      children: [
        Text(k, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const Spacer(),
        Text(
          v,
          textDirection: ltr ? TextDirection.ltr : null,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  /// Paymob (card payments): connected or not, from the server settings.
  Widget _paymobCard() {
    final p = _paymob;
    final error = _paymentsError;
    final configured = p?.flag('configured') ?? false;
    final missing = p == null ? const <String>[] : [for (final m in (p['missing'] as List? ?? const [])) '$m'];
    final status = error != null
        ? adminText(context, ar: 'مقدرناش نجيب الحالة: $error', en: 'Could not load the status: $error')
        : p == null
            ? adminText(context, ar: 'جاري التحميل...', en: 'Loading...')
            : configured
                ? adminText(context, ar: 'متصل ومتظبط على السيرفر', en: 'Connected and configured on the server')
                : adminText(context,
                    ar: 'مش متظبط: ناقص ${missing.join('، ')} في إعدادات Paymob على السيرفر',
                    en: 'Not configured: missing ${missing.join(', ')} in the server Paymob settings');
    final color = error != null || (p != null && !configured) ? AppColors.danger : AppColors.successDark;
    return AdminCard(
      child: Row(children: [
        MotionIcon(Icons.payment, color: AppColors.info),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(adminText(context, ar: 'Paymob — الدفع بالكارت (فيزا / ماستركارد / ميزة)', en: 'Paymob — card payments (Visa / Mastercard / Meeza)'),
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(status, style: TextStyle(fontSize: 11, color: p == null && error == null ? AppColors.textSecondary : color)),
          ]),
        ),
      ]),
    );
  }
}
