import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/account_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// نفس شروط السيرفر: 9 حروف على الأقل، حرف كبير وصغير ورقم ورمز.
bool isStrongPassword(String value) =>
    value.length >= 9 &&
    value.contains(RegExp('[A-Z]')) &&
    value.contains(RegExp('[a-z]')) &&
    value.contains(RegExp('[0-9]')) &&
    value.contains(RegExp('[^A-Za-z0-9]'));

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _mismatch => _confirm.text.isNotEmpty && _confirm.text != _next.text;
  bool get _valid => _current.text.isNotEmpty && isStrongPassword(_next.text) && _confirm.text == _next.text;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await sl<ProductsUnifiedApi>()
        .changePassword(current: _current.text, next: _next.text, confirm: _confirm.text);
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _busy = false;
        _error = result.message;
      });
      return;
    }
    showProductsMessage(context, tr(context, 'اتغيرت كلمة المرور', 'Password changed'));
    Navigator.of(context).pop();
  }

  Widget _field(String label, TextEditingController controller) => OpsField(
        label: label,
        controller: controller,
        obscure: true,
        required: true,
        onChanged: (_) => setState(() {}),
      );

  @override
  Widget build(BuildContext context) => ProductsPage(
        title: tr(context, 'تغيير كلمة المرور', 'Change password'),
        body: ListView(
          padding: kProductsPagePadding,
          children: [
            OpsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field(tr(context, 'كلمة المرور الحالية', 'Current password'), _current),
                  _field(tr(context, 'كلمة المرور الجديدة', 'New password'), _next),
                  _field(tr(context, 'تأكيد كلمة المرور الجديدة', 'Confirm the new password'), _confirm),
                  Text(
                    tr(context, '9 حروف على الأقل، وفيها حرف إنجليزي كبير وصغير ورقم ورمز (زي @ أو #).',
                        'At least 9 characters with upper and lower case letters, a digit and a symbol (like @ or #).'),
                    style: cardMetaStyle,
                  ),
                  if (_mismatch || _error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error ?? tr(context, 'التأكيد مش زي كلمة المرور الجديدة', 'The passwords do not match'),
                        style: TextStyle(fontSize: 12.5, color: AppColors.danger),
                      ),
                    ),
                  const SizedBox(height: 14),
                  ProductAction(
                    label: tr(context, 'حفظ', 'Save'),
                    solid: true,
                    height: 48,
                    busy: _busy,
                    onPressed: _valid ? _save : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OpsButton(
              label: tr(context, 'تسجيل الخروج', 'Log out'),
              icon: Icons.logout,
              kind: OpsButtonKind.danger,
              onPressed: () => confirmLogout(context, () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                widget.onLogout();
              }),
            ),
          ],
        ),
      );
}
