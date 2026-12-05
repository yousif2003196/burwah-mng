import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/supervisor_wallet/data/supervisor_wallet_api.dart';

/// Withdraw sheet (Withdraw.png + WithdrawMethods.png). Returns true when a
/// request was sent. Shared by the couriers supervisor and the traffic manager.
Future<bool> showWithdrawSheet(BuildContext context, SupervisorWallet wallet) async =>
    await showOpsSheet<bool>(context, (_) => _WithdrawSheet(wallet: wallet)) ?? false;

class _WithdrawSheet extends StatefulWidget {
  const _WithdrawSheet({required this.wallet});
  final SupervisorWallet wallet;

  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  static const _methods = ['bank', 'wallet', 'instapay'];
  late int _method = (() {
    final i = _methods.indexOf(widget.wallet.saved?.method ?? 'bank');
    return i < 0 ? 0 : i;
  })();
  final _amount = TextEditingController();
  late final _bank = TextEditingController(text: widget.wallet.saved?.bankName ?? '');
  late final _holder = TextEditingController(text: widget.wallet.saved?.holderName ?? '');
  late final _account = TextEditingController(text: widget.wallet.saved?.account ?? '');
  bool _save = true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_amount, _bank, _holder, _account]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _value => double.tryParse(_amount.text.trim()) ?? 0;

  Future<void> _submit() async {
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      final result = await sl<SupervisorWalletApi>().withdraw(
        amount: _value,
        method: _methods[_method],
        bankName: _bank.text.trim(),
        holderName: _holder.text.trim(),
        account: _account.text.trim(),
        save: _save,
      );
      return result.fold((f) => (ok: false, message: f.message), (m) => (ok: true, message: m));
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.wallet;
    final valid = _value >= w.minWithdrawal && _value <= w.available && _holder.text.trim().length >= 3 && _account.text.trim().length >= 5 && (_method != 0 || _bank.text.trim().length >= 2);
    final quick = [100.0, 250.0, 500.0, 1000.0].where((v) => v <= w.available).toList();
    return OpsSheetBody(
      title: tr(context, 'سحب من المحفظة', 'Withdraw'),
      subtitle: tr(context, 'الطلب بيروح للمشرف المالي والمبلغ بيتحجز لحد التحويل',
          'The request goes to the finance supervisor; the amount is held until paid'),
      icon: Icons.account_balance_wallet_outlined,
      children: [
        OpsCard(
          dark: true,
          child: Row(children: [
            Expanded(child: OpsInfo(tr(context, 'الرصيد المتاح', 'Available'), money(w.available), dark: true)),
            Expanded(child: OpsInfo(tr(context, 'أقل مبلغ للسحب', 'Minimum'), money(w.minWithdrawal), dark: true)),
          ]),
        ),
        OpsField(
          label: tr(context, 'المبلغ', 'Amount'),
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          suffix: tr(context, 'ج', 'EGP'),
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OpsPill(
            label: tr(context, 'كل الرصيد', 'All balance'),
            selected: _value == w.available && w.available > 0,
            onTap: () => setState(() => _amount.text = w.available.toStringAsFixed(0)),
          ),
          for (final v in quick)
            OpsPill(label: money(v), selected: _value == v, onTap: () => setState(() => _amount.text = v.toStringAsFixed(0))),
        ]),
        const SizedBox(height: 14),
        OpsLabel(tr(context, 'طريقة الاستلام', 'Payout method'), required: true),
        OpsSegmented(
          labels: [
            tr(context, 'حساب بنكي', 'Bank account'),
            tr(context, 'محفظة إلكترونية', 'E-wallet'),
            tr(context, 'إنستاباي', 'InstaPay'),
          ],
          index: _method,
          onChanged: (i) => setState(() => _method = i),
        ),
        const SizedBox(height: 12),
        if (_method == 0)
          OpsField(label: tr(context, 'البنك', 'Bank'), controller: _bank, required: true, onChanged: (_) => setState(() {})),
        OpsField(
          label: switch (_method) {
            0 => tr(context, 'اسم صاحب الحساب', 'Account holder'),
            1 => tr(context, 'اسم صاحب المحفظة', 'Wallet holder'),
            _ => tr(context, 'الاسم المسجّل', 'Registered name'),
          },
          controller: _holder,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        OpsField(
          label: switch (_method) {
            0 => tr(context, 'رقم الحساب أو IBAN', 'Account number or IBAN'),
            1 => tr(context, 'رقم الموبايل المربوط', 'Linked mobile number'),
            _ => tr(context, 'العنوان أو رقم الموبايل', 'Address or mobile number'),
          },
          controller: _account,
          keyboardType: _method == 0 ? TextInputType.text : TextInputType.phone,
          textDirection: TextDirection.ltr,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        CheckboxListTile(
          value: _save,
          onChanged: (v) => setState(() => _save = v ?? false),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: AppColors.primaryDark,
          title: Text(tr(context, 'احفظ البيانات للمرة الجاية', 'Save details for next time')),
        ),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'تأكيد طلب السحب', 'Confirm withdrawal'),
          busy: _busy,
          onPressed: valid && !_busy ? _submit : null,
        ),
      ],
    );
  }
}
