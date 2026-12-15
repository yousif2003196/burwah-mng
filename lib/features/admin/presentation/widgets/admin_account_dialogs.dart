import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/security/admin_action_guard.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/utils/account_validators.dart';
import 'package:barwah_app/features/admin/data/admin_account_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';

/// The server rules for a password (Program.cs → AddIdentity): 9+ characters
/// with a small letter, a capital letter, a digit and a symbol.
String? adminPasswordProblem(BuildContext context, String value) {
  final ok = value.length >= 9 &&
      RegExp(r'[a-z]').hasMatch(value) &&
      RegExp(r'[A-Z]').hasMatch(value) &&
      RegExp(r'\d').hasMatch(value) &&
      RegExp(r'[^A-Za-z0-9]').hasMatch(value);
  if (ok) return null;
  return adminText(context,
      ar: 'كلمة المرور 9 حروف على الأقل وفيها حرف سمول وحرف كابيتال ورقم ورمز (مثل @ أو #)',
      en: 'At least 9 characters with a small letter, a capital letter, a digit and a symbol');
}

/// Changes the admin's sign-in email (`api/AdminAccount/change-email`).
/// On success every session ends, so the app goes back to the login screen.
Future<void> showAdminChangeEmailDialog(BuildContext context) async {
  if (!await confirmAdminAction(context, reason: 'أكّد هويتك عشان تغيّر الإيميل')) return;
  if (!context.mounted) return;
  final email = TextEditingController();
  final password = TextEditingController();
  final message = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final arabic = adminIsArabic(dialogContext);
      String? error;
      var busy = false;
      return StatefulBuilder(
        builder: (_, setState) {
          Future<void> submit() async {
            final value = email.text.trim();
            final problem = AccountValidators.emailError(value, arabic: arabic);
            if (problem != null) {
              setState(() => error = problem);
              return;
            }
            if (value == AuthSession.email.trim().toLowerCase()) {
              setState(() => error = adminText(dialogContext,
                  ar: 'ده نفس إيميلك الحالي', en: 'That is already your email'));
              return;
            }
            if (password.text.isEmpty) {
              setState(() => error = adminText(dialogContext,
                  ar: 'اكتب كلمة المرور الحالية', en: 'Enter your current password'));
              return;
            }
            setState(() {
              busy = true;
              error = null;
            });
            try {
              final reply = await sl<AdminAccountApi>()
                  .changeEmail(newEmail: value, currentPassword: password.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext, reply);
            } on AdminAccountException catch (e) {
              setState(() {
                busy = false;
                error = e.message;
              });
            }
          }

          return AlertDialog(
            title: Text(adminText(dialogContext,
                ar: 'تغيير البريد الإلكتروني', en: 'Change email')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    adminText(dialogContext,
                        ar: 'الإيميل الجديد هيبقى إيميل الدخول. بعد الحفظ هتخرج من كل الأجهزة وتدخل تاني بيه.',
                        en: 'The new email becomes your sign-in. After saving you are signed out everywhere.'),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    inputFormatters: AccountValidators.emailFormatters,
                    decoration: InputDecoration(
                      labelText: adminText(dialogContext, ar: 'الإيميل الجديد', en: 'New email'),
                      hintText: 'name123@berwah.app',
                    ),
                  ),
                  TextField(
                    controller: password,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: adminText(dialogContext, ar: 'كلمة المرور الحالية', en: 'Current password'),
                      errorText: error,
                      errorMaxLines: 3,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext),
                child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel')),
              ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(adminText(dialogContext, ar: 'حفظ', en: 'Save')),
              ),
            ],
          );
        },
      );
    },
  );
  // Controllers are left to the garbage collector (disposing them right after
  // the dialog closes can crash during its exit animation).
  if (message == null) return;
  _endSession(message.isEmpty
      ? 'تم تغيير الإيميل. سجّل الدخول من جديد بالإيميل الجديد.'
      : message);
}

/// Changes the admin's password (`api/AdminAccount/change-password`). On
/// success every session ends and the app goes back to the login screen.
Future<void> showAdminChangePasswordDialog(BuildContext context) async {
  if (!await confirmAdminAction(context, reason: 'أكّد هويتك عشان تغيّر كلمة المرور')) return;
  if (!context.mounted) return;
  final current = TextEditingController();
  final next = TextEditingController();
  final confirm = TextEditingController();
  final message = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      String? error;
      var busy = false;
      return StatefulBuilder(
        builder: (_, setState) {
          Future<void> submit() async {
            if (current.text.isEmpty || next.text.isEmpty) {
              setState(() => error = adminText(dialogContext, ar: 'املأ كل الحقول', en: 'Fill all fields'));
              return;
            }
            final problem = adminPasswordProblem(dialogContext, next.text);
            if (problem != null) {
              setState(() => error = problem);
              return;
            }
            if (next.text != confirm.text) {
              setState(() => error = adminText(dialogContext,
                  ar: 'كلمتين المرور مش متطابقين', en: 'Passwords do not match'));
              return;
            }
            if (next.text == current.text) {
              setState(() => error = adminText(dialogContext,
                  ar: 'كلمة المرور الجديدة لازم تختلف عن الحالية',
                  en: 'The new password must differ from the current one'));
              return;
            }
            setState(() {
              busy = true;
              error = null;
            });
            try {
              final reply = await sl<AdminAccountApi>()
                  .changePassword(currentPassword: current.text, newPassword: next.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext, reply);
            } on AdminAccountException catch (e) {
              setState(() {
                busy = false;
                error = e.message;
              });
            }
          }

          Widget field(TextEditingController c, String ar, String en, {String? errorText}) => TextField(
                controller: c,
                obscureText: true,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: adminText(dialogContext, ar: ar, en: en),
                  errorText: errorText,
                  errorMaxLines: 3,
                ),
              );

          return AlertDialog(
            title: Text(adminText(dialogContext, ar: 'تغيير كلمة المرور', en: 'Change password')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  field(current, 'كلمة المرور الحالية', 'Current password'),
                  field(next, 'كلمة المرور الجديدة', 'New password'),
                  field(confirm, 'تأكيد كلمة المرور', 'Confirm password', errorText: error),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext),
                child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel')),
              ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(adminText(dialogContext, ar: 'حفظ', en: 'Save')),
              ),
            ],
          );
        },
      );
    },
  );
  if (message == null) return;
  _endSession(message.isEmpty ? 'تم تغيير كلمة المرور. سجّل الدخول من جديد.' : message);
}

/// The server already revoked every session; go to the login screen with the
/// message (the app's expiry handler also forgets the saved tokens).
void _endSession(String message) {
  AdminActionGuard.reset();
  AuthSession.revokedMessage = message;
  AuthSession.notifyExpired();
}
