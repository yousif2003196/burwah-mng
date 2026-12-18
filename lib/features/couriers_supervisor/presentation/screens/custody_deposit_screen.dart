import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/doc_viewer.dart';

/// Deposit custody (Deposit.png): total custody, the company account (from
/// the server), the deposit form with a required receipt (image or PDF), and
/// past deposits. The finance supervisor confirms.
class CustodyDepositScreen extends StatefulWidget {
  const CustodyDepositScreen({super.key, this.focusId});

  /// The deposit a notification pointed at (confirmed or rejected by finance):
  /// shown first, outlined.
  final int? focusId;

  @override
  State<CustodyDepositScreen> createState() => _CustodyDepositScreenState();
}

class _CustodyDepositScreenState extends State<CustodyDepositScreen> {
  late final _cubit = RemoteCubit<CustodyOverview>(csRepo.custody)..load();
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _dateText = TextEditingController(text: dateOf(DateTime.now()));
  DateTime _date = DateTime.now();
  ({String path, String name})? _file;
  bool _busy = false;

  bool _isFocused(CustodyDepositEntry d) => widget.focusId != null && d.id == widget.focusId;

  @override
  void dispose() {
    _cubit.close();
    _amount.dispose();
    _reference.dispose();
    _dateText.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (result.isEmpty) return;
    final file = result.single;
    if (file.path != null) {
      setState(() => _file = (path: file.path!, name: file.name));
    }
  }

  Future<void> _takePhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80);
    if (x != null) setState(() => _file = (path: x.path, name: x.name));
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now(),
    );
    if (d != null) {
      setState(() => _date = d);
      _dateText.text = dateOf(d);
    }
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final ok = await perform(
      context,
      csRepo.deposit(
        amount: double.parse(_amount.text.trim()),
        date: _date,
        reference: _reference.text.trim(),
        filePath: _file!.path,
        fileName: _file!.name,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _amount.clear();
      _reference.clear();
      setState(() => _file = null);
      _cubit.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'إيداع العهدة', 'Deposit custody'),
      subtitle: tr(context, 'المشرف المالي هو اللي بيأكّد', 'The finance supervisor confirms'),
      body: OpsRemoteList<CustodyOverview>(
        cubit: _cubit,
        builder: (context, c) {
          final amount = double.tryParse(_amount.text.trim()) ?? 0;
          final valid = amount > 0 && amount <= c.onHand + 0.009 && _reference.text.trim().length >= 3 && _file != null;
          return [
            for (final d in c.deposits)
              if (_isFocused(d)) _depositCard(d, focused: true),
            OpsCard(
              dark: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(context, 'إجمالي العهدة معايا', 'Custody on hand'), style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
                Text(money(c.onHand), style: TextStyle(color: onDark, fontSize: 26, fontWeight: FontWeight.w800)),
                Text(
                  tr(context, 'من ${c.couriersCount} مناديب · بيتراجع ${money(c.pendingDeposits)}', 'From ${c.couriersCount} couriers · under review ${money(c.pendingDeposits)}'),
                  style: TextStyle(color: onDarkMuted, fontSize: 12),
                ),
              ]),
            ),
            if (c.companyAccount != null)
              OpsCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  OpsSectionTitle(tr(context, 'حساب الشركة', 'Company account')),
                  OpsInfo(tr(context, 'البنك', 'Bank'), c.companyAccount!.bankName),
                  const SizedBox(height: 6),
                  OpsInfo(tr(context, 'اسم الحساب', 'Account name'), c.companyAccount!.accountName),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(child: OpsInfo(tr(context, 'رقم الحساب', 'Account number'), c.companyAccount!.accountNumber)),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () => Clipboard.setData(ClipboardData(text: c.companyAccount!.accountNumber)),
                    ),
                  ]),
                ]),
              )
            else
              OpsNote(tr(context, 'مفيش حساب شركة متسجّل، كلّم المشرف المالي.', 'No company account set; contact finance.'), tone: OpsTone.warning),
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OpsField(
                  label: tr(context, 'المبلغ', 'Amount'),
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  suffix: tr(context, 'ج', 'EGP'),
                  required: true,
                  onChanged: (_) => setState(() {}),
                ),
                OpsField(
                  label: tr(context, 'تاريخ الإيداع', 'Deposit date'),
                  controller: _dateText,
                  readOnly: true,
                  required: true,
                  onTap: _pickDate,
                ),
                OpsField(label: tr(context, 'رقم العملية', 'Transaction number'), controller: _reference, required: true, onChanged: (_) => setState(() {})),
                OpsLabel(tr(context, 'صورة أو PDF الإيصال', 'Receipt image or PDF'), required: true),
                if (_file != null)
                  OpsNote(_file!.name, tone: OpsTone.success)
                else
                  const SizedBox.shrink(),
                OpsButtonRow(children: [
                  OpsButton(label: tr(context, 'اختيار ملف', 'Choose file'), icon: Icons.attach_file, kind: OpsButtonKind.outline, onPressed: _pickFile),
                  OpsButton(label: tr(context, 'تصوير', 'Camera'), icon: Icons.photo_camera_outlined, kind: OpsButtonKind.outline, onPressed: _takePhoto),
                ]),
                const SizedBox(height: 12),
                OpsButton(label: tr(context, 'إرسال الإيداع', 'Submit deposit'), busy: _busy, onPressed: valid && !_busy ? _submit : null),
              ]),
            ),
            if (c.deposits.any((d) => !_isFocused(d))) OpsSectionTitle(tr(context, 'الإيداعات اللي فاتت', 'Past deposits')),
            for (final d in c.deposits)
              if (!_isFocused(d)) _depositCard(d),
          ];
        },
      ),
    );
  }

  /// One past deposit; [focused] when a notification opened the screen for it.
  Widget _depositCard(CustodyDepositEntry d, {bool focused = false}) => OpsCard(
      focused: focused,
      onTap: d.receiptUrl == null ? null : () => openDocument(context, d.receiptUrl, d.referenceNumber),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(money(d.amount), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            Text('${dateOf(d.depositDate)} · ${d.referenceNumber}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            if (d.status == 'rejected' && d.rejectReason.isNotEmpty)
              Text(tr(context, 'السبب: ${d.rejectReason}', 'Reason: ${d.rejectReason}'), style: TextStyle(fontSize: 12, color: AppColors.danger)),
          ]),
        ),
        OpsBadge(
          switch (d.status) {
            'confirmed' => tr(context, 'اتأكّد', 'Confirmed'),
            'rejected' => tr(context, 'اترفض', 'Rejected'),
            _ => tr(context, 'بيتراجع', 'Under review'),
          },
          tone: switch (d.status) { 'confirmed' => OpsTone.success, 'rejected' => OpsTone.danger, _ => OpsTone.warning },
        ),
      ]),
    );
}
