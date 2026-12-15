import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/admin/data/admin_account_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';

/// Asks the admin for the second-factor PIN and checks it ON THE SERVER
/// (`api/AdminAccount/pin/verify`). Nothing is accepted locally: offline means
/// the check fails with an error.
///
/// Returns true when the PIN passed, or when two-step verification is off on
/// the server (unless [force] is set, e.g. as the fallback for a device
/// without a screen lock). If the server has no PIN yet (an older device-only
/// PIN), the admin is asked to save one on the server first, confirmed with
/// the account password.
Future<bool> confirmAdminPin(
  BuildContext context, {
  String? reasonAr,
  String? reasonEn,
  String email = 'admin',
  bool logAttempts = true,
  bool force = false,
}) async {
  final api = sl<AdminAccountApi>();
  final AdminPinStatus status;
  try {
    status = await api.pinStatus();
  } on AdminAccountException catch (error) {
    if (context.mounted) AppSnackBar.showError(context, error.message);
    return false;
  }
  if (!context.mounted) return false;
  if (status.locked) {
    AppSnackBar.showError(
      context,
      adminText(context,
          ar: 'محاولات كتير غلط. جرّب تاني بعد ${_minutes(status.lockedSeconds)} دقيقة',
          en: 'Too many wrong attempts. Try again in ${_minutes(status.lockedSeconds)} min'),
    );
    return false;
  }
  if (!force && !status.twoFactorEnabled) return true;
  if (!status.hasPin) return showSetServerPinDialog(context, migrating: true);

  return _pinDialog(
    context,
    titleAr: 'تأكيد الهوية (2FA)',
    titleEn: 'Confirm identity (2FA)',
    reasonAr: reasonAr,
    reasonEn: reasonEn,
    onSubmit: (dialogContext, pin) async {
      final check = await api.verifyPin(pin);
      return switch (check.result) {
        AdminPinCheckResult.ok => const _PinOutcome.done(),
        AdminPinCheckResult.wrong => _PinOutcome.retry(check.message),
        AdminPinCheckResult.locked ||
        AdminPinCheckResult.notSet =>
          _PinOutcome.fail(check.message),
      };
    },
  );
}

/// First-time (or migration) setup: saves a 6-digit PIN on the server,
/// confirmed with the account password. Returns true when saved.
Future<bool> showSetServerPinDialog(BuildContext context, {bool migrating = false}) async {
  final password = TextEditingController();
  final pin = TextEditingController();
  final confirm = TextEditingController();
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      String? error;
      var busy = false;
      return StatefulBuilder(
        builder: (_, setState) {
          Future<void> submit() async {
            final p = westernDigits(pin.text.trim());
            if (password.text.isEmpty) {
              setState(() => error = adminText(dialogContext, ar: 'اكتب كلمة المرور', en: 'Enter your password'));
              return;
            }
            if (!RegExp(r'^\d{6}$').hasMatch(p)) {
              setState(() => error = adminText(dialogContext, ar: 'الرمز 6 أرقام', en: 'PIN must be 6 digits'));
              return;
            }
            if (p != westernDigits(confirm.text.trim())) {
              setState(() => error = adminText(dialogContext, ar: 'الرمزين مش متطابقين', en: 'PINs do not match'));
              return;
            }
            setState(() {
              busy = true;
              error = null;
            });
            try {
              await sl<AdminAccountApi>().setPin(pin: p, currentPassword: password.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } on AdminAccountException catch (e) {
              setState(() {
                busy = false;
                error = e.message;
              });
            }
          }

          return AlertDialog(
            title: Text(adminText(dialogContext,
                ar: 'احفظ رمز PIN على السيرفر', en: 'Save your PIN on the server')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    adminText(dialogContext,
                        ar: migrating
                            ? 'رمز PIN بقى بيتحفظ ويتأكد على السيرفر مش على الجهاز. اكتب كلمة مرور حسابك واختار رمز من 6 أرقام.'
                            : 'اكتب كلمة مرور حسابك واختار رمز من 6 أرقام.',
                        en: migrating
                            ? 'The PIN is now stored and checked on the server, not on this device. Enter your account password and choose a 6-digit PIN.'
                            : 'Enter your account password and choose a 6-digit PIN.'),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: password,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: adminText(dialogContext, ar: 'كلمة المرور الحالية', en: 'Current password'),
                    ),
                  ),
                  _pinField(dialogContext, pin, ar: 'الرمز الجديد (6 أرقام)', en: 'New PIN (6 digits)'),
                  _pinField(dialogContext, confirm, ar: 'تأكيد الرمز', en: 'Confirm PIN', error: error),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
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
  // Controllers are left to the garbage collector: disposing them right after
  // the dialog closes can crash while its exit animation still uses them.
  return saved == true;
}

/// Changes the server PIN, proven with the old PIN or the account password.
Future<bool> showChangeServerPinDialog(BuildContext context) async {
  final proof = TextEditingController();
  final pin = TextEditingController();
  final confirm = TextEditingController();
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      String? error;
      var busy = false;
      var usePassword = false;
      return StatefulBuilder(
        builder: (_, setState) {
          Future<void> submit() async {
            final p = westernDigits(pin.text.trim());
            if (proof.text.trim().isEmpty) {
              setState(() => error = adminText(dialogContext,
                  ar: usePassword ? 'اكتب كلمة المرور' : 'اكتب الرمز القديم',
                  en: usePassword ? 'Enter your password' : 'Enter the old PIN'));
              return;
            }
            if (!RegExp(r'^\d{6}$').hasMatch(p)) {
              setState(() => error = adminText(dialogContext, ar: 'الرمز 6 أرقام', en: 'PIN must be 6 digits'));
              return;
            }
            if (p != westernDigits(confirm.text.trim())) {
              setState(() => error = adminText(dialogContext, ar: 'الرمزين مش متطابقين', en: 'PINs do not match'));
              return;
            }
            setState(() {
              busy = true;
              error = null;
            });
            try {
              await sl<AdminAccountApi>().changePin(
                newPin: p,
                oldPin: usePassword ? null : westernDigits(proof.text.trim()),
                currentPassword: usePassword ? proof.text : null,
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } on AdminAccountException catch (e) {
              setState(() {
                busy = false;
                error = e.message;
              });
            }
          }

          return AlertDialog(
            title: Text(adminText(dialogContext, ar: 'تغيير رمز PIN', en: 'Change PIN')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (usePassword)
                    TextField(
                      controller: proof,
                      obscureText: true,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: adminText(dialogContext, ar: 'كلمة المرور الحالية', en: 'Current password'),
                      ),
                    )
                  else
                    _pinField(dialogContext, proof, ar: 'الرمز القديم', en: 'Old PIN'),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                                usePassword = !usePassword;
                                proof.clear();
                                error = null;
                              }),
                      child: Text(
                        adminText(dialogContext,
                            ar: usePassword ? 'أكّد بالرمز القديم' : 'نسيت الرمز؟ أكّد بكلمة المرور',
                            en: usePassword ? 'Confirm with the old PIN' : 'Forgot it? Use your password'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  _pinField(dialogContext, pin, ar: 'الرمز الجديد (6 أرقام)', en: 'New PIN (6 digits)'),
                  _pinField(dialogContext, confirm, ar: 'تأكيد الرمز', en: 'Confirm PIN', error: error),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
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
  return saved == true;
}

/// Turns two-step verification on or off on the server, confirmed with the
/// PIN. Returns true when changed.
Future<bool> showServerTwoFactorDialog(BuildContext context, {required bool enable}) => _pinDialog(
      context,
      titleAr: enable ? 'تشغيل التحقق بخطوتين' : 'إيقاف التحقق بخطوتين',
      titleEn: enable ? 'Turn on 2FA' : 'Turn off 2FA',
      reasonAr: 'اكتب رمز PIN للتأكيد.',
      reasonEn: 'Enter your PIN to confirm.',
      onSubmit: (dialogContext, pin) async {
        try {
          await sl<AdminAccountApi>().setTwoFactor(enabled: enable, pin: pin);
          return const _PinOutcome.done();
        } on AdminAccountException catch (e) {
          return _PinOutcome.retry(e.message);
        }
      },
    );

class _PinOutcome {
  const _PinOutcome.done()
      : passed = true,
        close = true,
        message = null;
  const _PinOutcome.retry(this.message)
      : passed = false,
        close = false;
  const _PinOutcome.fail(this.message)
      : passed = false,
        close = true;

  final bool passed;
  final bool close;
  final String? message;
}

Future<bool> _pinDialog(
  BuildContext context, {
  required String titleAr,
  required String titleEn,
  String? reasonAr,
  String? reasonEn,
  required Future<_PinOutcome> Function(BuildContext dialogContext, String pin) onSubmit,
}) async {
  final controller = TextEditingController();
  String? failure;
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      String? error;
      var busy = false;
      return StatefulBuilder(
        builder: (_, setState) {
          Future<void> submit() async {
            final pin = westernDigits(controller.text.trim());
            if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
              setState(() => error = adminText(dialogContext, ar: 'الرمز 6 أرقام', en: 'PIN must be 6 digits'));
              return;
            }
            setState(() {
              busy = true;
              error = null;
            });
            _PinOutcome outcome;
            try {
              outcome = await onSubmit(dialogContext, pin);
            } on AdminAccountException catch (e) {
              outcome = _PinOutcome.fail(e.message);
            }
            if (!dialogContext.mounted) return;
            if (outcome.close) {
              failure = outcome.passed ? null : outcome.message;
              Navigator.pop(dialogContext, outcome.passed);
              return;
            }
            controller.clear();
            setState(() {
              busy = false;
              error = outcome.message;
            });
          }

          return AlertDialog(
            title: Text(adminText(dialogContext, ar: titleAr, en: titleEn)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (reasonAr != null && reasonEn != null) ...[
                  Text(adminText(dialogContext, ar: reasonAr, en: reasonEn),
                      style: const TextStyle(fontSize: 12.5)),
                  const SizedBox(height: 10),
                ],
                _pinField(dialogContext, controller,
                    ar: 'رمز الأمان (6 أرقام)', en: 'Security PIN (6 digits)', error: error, autofocus: true),
              ],
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
                child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel')),
              ),
              FilledButton(
                onPressed: busy ? null : submit,
                child: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(adminText(dialogContext, ar: 'تأكيد', en: 'Confirm')),
              ),
            ],
          );
        },
      );
    },
  );
  final message = failure;
  if (message != null && message.isNotEmpty && context.mounted) {
    AppSnackBar.showError(context, message);
  }
  return result == true;
}

Widget _pinField(
  BuildContext context,
  TextEditingController controller, {
  required String ar,
  required String en,
  String? error,
  bool autofocus = false,
}) =>
    TextField(
      controller: controller,
      autofocus: autofocus,
      obscureText: true,
      keyboardType: TextInputType.number,
      maxLength: 6,
      textDirection: TextDirection.ltr,
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹]'))],
      decoration: InputDecoration(
        labelText: adminText(context, ar: ar, en: en),
        errorText: error,
        errorMaxLines: 3,
        counterText: '',
      ),
    );

int _minutes(int seconds) => seconds <= 0 ? 1 : (seconds + 59) ~/ 60;

/// Converts Arabic-Indic/Persian digits to 0-9 so validation accepts them.
String westernDigits(String input) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    final a = arabic.indexOf(ch);
    final p = persian.indexOf(ch);
    buffer.write(a >= 0 ? '$a' : (p >= 0 ? '$p' : ch));
  }
  return buffer.toString();
}
