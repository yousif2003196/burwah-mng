import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';

/// Change a supervisor's password (TM_Password.png): new + confirm, and
/// «log out of every device». The server writes it to the audit log.
/// Returns true when the server accepted it.
Future<bool?> showTmPasswordSheet(BuildContext context, {required int supervisorId, required String name}) =>
    showOpsSheet<bool>(context, (_) => _PasswordSheet(supervisorId: supervisorId, name: name));

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet({required this.supervisorId, required this.name});
  final int supervisorId;
  final String name;

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _logoutAll = true;
  bool _busy = false;

  @override
  void dispose() {
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  static bool _strong(String v) =>
      v.length >= 9 &&
      v.contains(RegExp(r'[A-Z]')) &&
      v.contains(RegExp(r'[a-z]')) &&
      v.contains(RegExp(r'[^A-Za-z0-9]'));

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await tmRun(context, () => tmApi.setPassword(widget.supervisorId, _new.text, logoutAll: _logoutAll));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    // Same policy as the server (Identity): 9+ characters, upper, lower and a
    // symbol. A weaker password used to reach the server and fail there.
    final strong = _strong(_new.text);
    final tooShort = _new.text.isNotEmpty && !strong;
    final mismatch = _confirm.text.isNotEmpty && _confirm.text != _new.text;
    final valid = strong && _confirm.text == _new.text;
    return OpsSheetBody(
      title: tr(context, 'تغيير كلمة المرور', 'Change password'),
      subtitle: widget.name,
      icon: Icons.lock_reset,
      children: [
        OpsField(
          label: tr(context, 'كلمة المرور الجديدة', 'New password'),
          controller: _new,
          obscure: true,
          required: true,
          textDirection: TextDirection.ltr,
          onChanged: (_) => setState(() {}),
        ),
        if (tooShort)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(tr(context, '9 حروف على الأقل فيها حرف كبير وحرف صغير ورمز (مثل @)', 'At least 9 characters with upper, lower and a symbol'), style: TextStyle(fontSize: 12, color: AppColors.danger)),
          ),
        OpsField(
          label: tr(context, 'تأكيد كلمة المرور', 'Confirm password'),
          controller: _confirm,
          obscure: true,
          required: true,
          textDirection: TextDirection.ltr,
          onChanged: (_) => setState(() {}),
        ),
        if (mismatch)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(tr(context, 'كلمتين المرور مش زي بعض', 'Passwords do not match'), style: TextStyle(fontSize: 12, color: AppColors.danger)),
          ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(tr(context, 'سجّل خروجه من كل الأجهزة', 'Log out of every device'),
              style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600)),
          value: _logoutAll,
          onChanged: (v) => setState(() => _logoutAll = v),
        ),
        OpsNote(tr(context, 'التغيير بيتسجّل في السجل الرقابي.', 'The change is written to the audit log.'), margin: EdgeInsets.zero),
      ],
      actions: [
        OpsButton(label: tr(context, 'حفظ كلمة المرور', 'Save password'), busy: _busy, onPressed: valid && !_busy ? _save : null),
      ],
    );
  }
}
