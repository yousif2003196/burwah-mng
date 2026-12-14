import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';

/// حساب إيداع العهدة: رقم الـ IBAN واسم الحساب اللي المناديب بيودعوا فيه العهدة من ماكينة ATM.
/// الأدمن العام بس هو اللي بيحدده ويغيّره، وكل تغيير بيتسجّل في «سجل تغييرات الإعدادات».
class AdminCustodyAccountScreen extends StatefulWidget {
  const AdminCustodyAccountScreen({super.key});

  @override
  State<AdminCustodyAccountScreen> createState() => _AdminCustodyAccountScreenState();
}

class _AdminCustodyAccountScreenState extends State<AdminCustodyAccountScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  final _bank = TextEditingController();
  final _name = TextEditingController();
  final _iban = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _configured = false;
  String? _error;
  String? _ibanError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bank.dispose();
    _name.dispose();
    _iban.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _api.custodyAccount();
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _bank.text = d.str('bankName');
        _name.text = d.str('accountName');
        _iban.text = d.str('iban');
        _configured = d.flag('configured');
        _loading = false;
      }),
    );
  }

  String get _cleanIban => _iban.text.replaceAll(RegExp(r'\s'), '').toUpperCase();

  Future<void> _save() async {
    final iban = _cleanIban;
    if (_name.text.trim().isEmpty) {
      setState(() => _ibanError = null);
      showAdminResult(context, (ok: false, message: tr(context, 'اكتب اسم الحساب', 'Enter the account name')));
      return;
    }
    if (!RegExp(r'^EG\d{27}$').hasMatch(iban)) {
      setState(() => _ibanError = tr(context, 'الـ IBAN المصري بيبدأ بـ EG وبعده 27 رقم', 'Egyptian IBAN: EG + 27 digits'));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(context, 'تغيير حساب إيداع العهدة', 'Change custody account')),
        content: Text(tr(context,
            'كل المناديب ومشرفين المناديب هيشوفوا الحساب الجديد على طول ويودعوا فيه. اتأكد إن الرقم صح.',
            'All couriers will see and deposit into the new account right away. Make sure it is correct.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr(context, 'رجوع', 'Back'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(context, 'احفظ', 'Save'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _saving = true;
      _ibanError = null;
    });
    final result = await _api.saveCustodyAccount(bankName: _bank.text, accountName: _name.text, iban: iban);
    if (!mounted) return;
    setState(() => _saving = false);
    showAdminResult(context, result, fallback: tr(context, 'اتحفظ الحساب', 'Saved'));
    if (result.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'حساب إيداع العهدة', 'Custody deposit account'),
      subtitle: tr(context, 'المناديب بيودعوا فيه العهدة من ماكينة ATM', 'Couriers deposit custody here via ATM'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!),
                    const SizedBox(height: 12),
                    OpsButton(label: tr(context, 'حاول تاني', 'Retry'), onPressed: _load),
                  ]),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    OpsNote(
                      _configured
                          ? tr(context,
                              'المندوب بيودع العهدة في الحساب ده ويبعت صور الإيصالات، والطلب بيروح للمدير المالي مباشرة يأكّد إن الفلوس وصلت. أنت بس اللي تقدر تغيّر الحساب.',
                              'Couriers deposit here and send receipts straight to finance. Only you can change this account.')
                          : tr(context,
                              'لسه مفيش حساب متحدد: المناديب مش هيقدروا يسلّموا العهدة لحد ما تحدده.',
                              'No account yet: couriers cannot hand over custody until you set one.'),
                      tone: _configured ? OpsTone.info : OpsTone.warning,
                    ),
                    OpsCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        OpsField(label: tr(context, 'اسم البنك', 'Bank name'), controller: _bank, hint: tr(context, 'مثلًا: البنك الأهلي المصري', 'e.g. National Bank of Egypt')),
                        const SizedBox(height: 12),
                        OpsField(label: tr(context, 'اسم الحساب', 'Account name'), controller: _name, required: true),
                        const SizedBox(height: 12),
                        OpsField(
                          label: 'IBAN',
                          controller: _iban,
                          required: true,
                          hint: 'EG00 0000 0000 0000 0000 0000 0000 0',
                          textDirection: TextDirection.ltr,
                          errorText: _ibanError,
                          onChanged: (_) {
                            if (_ibanError != null) setState(() => _ibanError = null);
                          },
                        ),
                      ]),
                    ),
                    OpsButton(
                      label: tr(context, 'احفظ الحساب', 'Save account'),
                      icon: Icons.save_outlined,
                      busy: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ),
    );
  }
}
