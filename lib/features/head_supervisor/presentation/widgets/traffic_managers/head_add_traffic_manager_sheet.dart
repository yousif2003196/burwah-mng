import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';

/// HS_AddTM: إضافة مدير حركة (بدل إضافة مشرف). مدير واحد لكل محافظة، والمحافظات
/// اللي عندها مدير مقفولة. يرجع رسالة السيرفر لما الإضافة تنجح.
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
  late Future<List<Map<String, dynamic>>> _governorates;
  int? _governorateId;
  bool _showAll = false;
  bool _hidePassword = true;
  bool _saving = false;
  String? _error;

  HeadSupervisorApiDataSource get _api => sl<HeadSupervisorApiDataSource>();

  @override
  void initState() {
    super.initState();
    _governorates = _api.getTrafficGovernorates();
  }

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

  Future<void> _submit() async {
    if (_governorateId == null) {
      setState(() => _error = _t('اختار المحافظة الأول', 'Pick a governorate first'));
      return;
    }
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final message = await _api.addTrafficManager(
        fullName: _name.text.trim(),
        email: _email.text.trim().toLowerCase(),
        phoneNumber: _phone.text.trim(),
        password: _password.text,
        governorateId: _governorateId!,
      );
      if (mounted) Navigator.of(context).pop(message.isEmpty ? _t('تم إضافة مدير الحركة', 'Traffic manager added') : message);
    } on HeadSupervisorApiRejection catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = _t('تعذر إضافة مدير الحركة، حاول تاني', 'Could not add the traffic manager, try again'));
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
                _t('مدير الحركة هو اللي بيضيف مشرفين محافظته (تجار، منتجات، مستعمل، وصلني، خدمات، مناديب).',
                    'The traffic manager adds the supervisors of their governorate.'),
                style: TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.warningDark, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            _card(
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text(_t('المحافظة', 'Governorate'),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  ),
                  Text(_t('مدير واحد لكل محافظة', 'One manager per governorate'),
                      style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                ]),
                const SizedBox(height: 10),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _governorates,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return TextButton.icon(
                        onPressed: () => setState(() => _governorates = _api.getTrafficGovernorates()),
                        icon: const Icon(Icons.refresh),
                        label: Text(_t('تعذر تحميل المحافظات، إعادة المحاولة', 'Could not load governorates, retry')),
                      );
                    }
                    if (!snap.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final all = snap.data!;
                    final shown = _showAll ? all : all.take(6).toList();
                    return Column(children: [
                      GridView.count(
                        crossAxisCount: 3,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.9,
                        children: [for (final g in shown) _governorateTile(g)],
                      ),
                      if (all.length > 6)
                        TextButton(
                          onPressed: () => setState(() => _showAll = !_showAll),
                          child: Text(
                            _showAll ? _t('أقل ▴', 'Less ▴') : _t('كل المحافظات ▾', 'All governorates ▾'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                    ]);
                  },
                ),
              ]),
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
                    validator: (v) => RegExp(r'^01[0125]\d{8}$').hasMatch((v ?? '').trim())
                        ? null
                        : _t('رقم موبايل مصري صحيح', 'A valid Egyptian mobile number')),
                _field(_email, _t('الإيميل', 'Email'), 'name@berwah.app',
                    keyboard: TextInputType.emailAddress,
                    validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim())
                        ? null
                        : _t('إيميل غير صحيح', 'Invalid email')),
                _field(_password, _t('كلمة المرور', 'Password'), _t('بتحددها إنت', 'You set it'),
                    obscure: _hidePassword,
                    suffix: IconButton(
                      icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hidePassword = !_hidePassword),
                    ),
                    validator: (v) => (v ?? '').length < 8
                        ? _t('8 حروف على الأقل', 'At least 8 characters')
                        : null),
              ]),
            ),
            const SizedBox(height: 12),
            _card(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_t('هيقدر يعمل إيه', 'What they can do'),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 6),
                for (final line in [
                  _t('يضيف مشرفين محافظته ويحدد منطقتهم وصلاحياتهم وكلمة مرورهم',
                      'Adds the governorate supervisors and sets their area, permissions and password'),
                  _t('يعلّق ويوجّه ويطلب حذف مشرفينه، ويعدّل قراراتهم',
                      'Suspends, directs and requests deletion of supervisors, and overrides their decisions'),
                  _t('يستقبل تصعيداتهم وشكاوى التجار ضدهم', 'Receives their escalations and merchant complaints against them'),
                  _t('يتابع مشرف المناديب بتاع محافظته', 'Follows the couriers supervisor of the governorate'),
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

  Widget _governorateTile(Map<String, dynamic> g) {
    final id = (g['id'] as num?)?.toInt();
    final taken = g['managerId'] != null;
    final selected = id != null && id == _governorateId;
    final name = headSupervisorText(context, arabic: '${g['ar'] ?? ''}', english: '${g['en'] ?? g['ar'] ?? ''}');
    return Tooltip(
      message: taken ? '${g['managerName'] ?? ''}' : '',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: taken || id == null ? null : () => setState(() {
              _governorateId = id;
              _error = null;
            }),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryDark
                : taken
                    ? AppColors.infoLight
                    : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.primaryDark : AppColors.cardBorder),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : taken ? AppColors.textSecondary : AppColors.textPrimary,
                )),
            if (taken)
              Text(_t('عندها مدير', 'Has a manager'),
                  style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          ]),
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
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboard,
          obscureText: obscure,
          validator: validator,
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
