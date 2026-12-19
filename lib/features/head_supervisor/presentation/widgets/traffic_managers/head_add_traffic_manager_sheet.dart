import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/utils/account_validators.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_add_supervisor_sheet.dart' show supervisorPasswordError;
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kind_editor.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kinds_api.dart' as tmk;
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_setup_screen.dart';

/// HS_AddTM: إضافة مدير حركة (بدل إضافة مشرف). مدير الحركة مش مربوط بمحافظة:
/// هو مدير للمشرفين اللي معاه، ومشرفينه ممكن يكونوا من أي محافظة.
/// يرجع رسالة السيرفر لما الإضافة تنجح.
Future<String?> showAddTrafficManagerSheet(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HeadAddTrafficManagerSheet(),
    );

class HeadAddTrafficManagerSheet extends StatefulWidget {
  const HeadAddTrafficManagerSheet({super.key});

  @override
  State<HeadAddTrafficManagerSheet> createState() =>
      _HeadAddTrafficManagerSheetState();
}

class _HeadAddTrafficManagerSheetState
    extends State<HeadAddTrafficManagerSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  final _kind = TmKindValue();
  bool _saving = false;
  String? _error;


  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _t(String ar, String en) =>
      headSupervisorText(context, arabic: ar, english: en);

  bool get _arabic => _t('ar', 'en') == 'ar';

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final kindError = _kind.error;
    if (kindError != null) {
      setState(() => _error = kindError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final created = await tmk.HeadTmKindsApi.createManager(
        fullName: _name.text.trim(),
        email: _email.text.trim().toLowerCase(),
        phone: _phone.text.trim(),
        password: _password.text,
        kind: _kind.kind,
        areaKeys: _kind.kind == tmk.tmKindGeneral ? const [] : _kind.areaKeys.toList(),
        managedTypes: _kind.kind == tmk.tmKindOperations ? _kind.types.toList() : const [],
      );
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.pop(created.message.isEmpty ? _t('تم إضافة مدير الحركة', 'Traffic manager added') : created.message);
      // خطوة إجبارية: إنشاء حسابات المشرفين اللي تحته.
      if (created.id > 0) {
        nav.push(MaterialPageRoute<void>(builder: (_) => HeadTmSetupScreen(managerId: created.id, mandatory: true)));
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() => _error = tmk.serverMessage(e, _t('تعذر إضافة مدير الحركة، حاول تاني', 'Could not add the traffic manager, try again')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background, // scaffold is see-through: the sheet had no fill
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + bottom),
      child: Form(
        key: _form,
        child: ListView(
          shrinkWrap: true,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: AppColors.cardBorder, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 12),
            Text(_t('إضافة مدير حركة', 'Add a traffic manager'),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(_t('المدير التنفيذي · بدل إضافة مشرف تجار أو خدمات أو منتجات',
                    'Executive manager · instead of adding a department supervisor'),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.warning.withValues(alpha: .4)),
              ),
              child: Text(
                _t('إنت اللي بتنشئ حسابات المشرفين تحت مدير الحركة وبتحدد نطاقهم. بعد الحفظ هتنشئ الحسابات المطلوبة تحته على طول.',
                    'You create the supervisor accounts under the traffic manager and set their areas. Right after saving you will create the required accounts.'),
                style: TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.warningDark, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            _card(
              Column(children: [
                _field(_name, _t('الاسم بالكامل', 'Full name'), _t('مثلًا: يحيى حسن', 'e.g. Yahia Hassan'),
                    validator: (v) => (v ?? '').trim().split(RegExp(r'\s+')).length < 2
                        ? _t('اكتب اسمين على الأقل', 'Enter at least two names')
                        : null),
                _field(_phone, _t('رقم التليفون', 'Phone'), '01X XXXX XXXX',
                    keyboard: TextInputType.phone,
                    formatters: AccountValidators.phoneFormatters,
                    validator: (v) => AccountValidators.phoneError(v, arabic: _arabic)),
                _field(_email, _t('الإيميل', 'Email'), 'name@berwah.app',
                    keyboard: TextInputType.emailAddress,
                    formatters: AccountValidators.emailFormatters,
                    validator: (v) => AccountValidators.emailError(v, arabic: _arabic)),
                _field(_password, _t('كلمة المرور', 'Password'), _t('بتحددها إنت', 'You set it'),
                    obscure: _hidePassword,
                    suffix: IconButton(
                      icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hidePassword = !_hidePassword),
                    ),
                    validator: (v) => supervisorPasswordError(context, v ?? '')),
              ]),
            ),
            const SizedBox(height: 12),
            _card(TmKindFields(value: _kind, onChanged: () => setState(() => _error = null), enabled: !_saving)),
            const SizedBox(height: 12),
            _card(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_t('هيقدر يعمل إيه', 'What they can do'),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 6),
                for (final line in [
                  _t('يتابع مشرفينه ويدير نطاقاتهم في أي محافظة (ملوش نطاق خاص بيه)، ويبعتلك «طلب إضافة مشرف» لو محتاج حد جديد',
                      'Follows their supervisors and manages their areas in any governorate (no scope of their own), and sends you a request for a new supervisor'),
                  _t('يعلّق ويوجّه ويطلب حذف مشرفينه، ويعدّل قراراتهم',
                      'Suspends, directs and requests deletion of supervisors, and overrides their decisions'),
                  _t('يستقبل تصعيداتهم وشكاوى التجار ضدهم', 'Receives their escalations and merchant complaints against them'),
                  _t('يتابع مشرفين المناديب بتوعه ونزاعات مناطقهم', 'Follows their couriers supervisors and their areas\' disputes'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $line', style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textPrimary)),
                  ),
              ]),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                child: _saving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Text(_t('إضافة مدير الحركة', 'Add traffic manager'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: child,
      );

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    TextInputType? keyboard,
    bool obscure = false,
    Widget? suffix,
    String? Function(String?)? validator,
    List<TextInputFormatter>? formatters,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboard,
          obscureText: obscure,
          validator: validator,
          inputFormatters: formatters,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            suffixIcon: suffix,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );
}
