import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/complaints/complaint_common.dart';

/// Actions on a complaint linked to a service or an order
/// (`complaints/{id}/compensate|suspend-provider|warn`).
class ComplaintLinkActionsApi {
  ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  Future<String> compensate(int complaintId, double amount, String note) =>
      _post(ApiEndpoints.bossComplaintCompensate(complaintId), {'amount': amount, 'note': note});

  Future<String> suspendProvider(int complaintId, String note) =>
      _post(ApiEndpoints.bossComplaintSuspendProvider(complaintId), {'note': note});

  Future<String> warn(int complaintId, String party, String note) =>
      _post(ApiEndpoints.bossComplaintWarn(complaintId), {'party': party, 'note': note});

  Future<String> _post(String path, Map<String, Object?> body) async {
    try {
      final response = await _api.post<Object>(path, data: body);
      final data = response.data;
      return data is Map ? '${data['message'] ?? ''}'.trim() : '';
    } on DioException catch (error) {
      final data = error.response?.data;
      final message = data is Map ? '${data['message'] ?? ''}'.trim() : '';
      throw ComplaintActionFailure(message.isEmpty ? 'تعذر تنفيذ الإجراء. حاول مرة أخرى.' : message);
    }
  }
}

class ComplaintActionFailure implements Exception {
  final String message;
  const ComplaintActionFailure(this.message);
  @override
  String toString() => message;
}

/// Compensation sheet: the amount (up to the order value) + the decision
/// reason. Returns the server message when executed.
Future<String?> showComplaintCompensationSheet(
  BuildContext context, {
  required int complaintId,
  required double maxAmount,
  required bool isOrder,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _CompensationSheet(complaintId: complaintId, maxAmount: maxAmount, isOrder: isOrder),
    );

class _CompensationSheet extends StatefulWidget {
  final int complaintId;
  final double maxAmount;
  final bool isOrder;
  const _CompensationSheet({required this.complaintId, required this.maxAmount, required this.isOrder});

  @override
  State<_CompensationSheet> createState() => _CompensationSheetState();
}

class _CompensationSheetState extends State<_CompensationSheet> {
  late final _amount = TextEditingController(
      text: widget.maxAmount > 0 ? widget.maxAmount.toStringAsFixed(widget.maxAmount.truncateToDouble() == widget.maxAmount ? 0 : 2) : '');
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.')) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'اكتب مبلغ التعويض');
      return;
    }
    if (widget.maxAmount > 0 && amount > widget.maxAmount) {
      setState(() => _error = 'التعويض أكبر من قيمة الطلب (${widget.maxAmount.toStringAsFixed(0)} ج.م)');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ComplaintLinkActionsApi().compensate(widget.complaintId, amount, _note.text.trim());
      if (!mounted) return;
      Navigator.of(context).pop(message.isEmpty ? 'اتبعت للمشرف المالي' : message);
    } on ComplaintActionFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isOrder
        ? headSupervisorText(context, arabic: 'استرداد المبلغ لمحفظة العميل', english: 'Refund to wallet')
        : headSupervisorText(context, arabic: 'تعويض العميل في المحفظة', english: 'Compensate in wallet');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ComplaintSheetHeader(
            title: title,
            subtitle: widget.maxAmount > 0
                ? headSupervisorText(context,
                    arabic: 'قيمة الطلب ${widget.maxAmount.toStringAsFixed(0)} ج.م، تقدر تقلل المبلغ. المشرف المالي هو اللي هينفّذ.',
                    english: 'Order value ${widget.maxAmount.toStringAsFixed(0)} EGP; you can lower it.')
                : headSupervisorText(context, arabic: 'المشرف المالي هو اللي هيضيف المبلغ لمحفظة العميل.', english: 'Finance adds it to the customer wallet.'),
            icon: Icons.account_balance_wallet_outlined,
            iconBackground: AppColors.successLight,
            enabled: !_busy,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _amount,
                enabled: !_busy,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: headSupervisorText(context, arabic: 'المبلغ', english: 'Amount'),
                  suffixText: 'ج.م',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _note,
                enabled: !_busy,
                minLines: 2,
                maxLines: 4,
                maxLength: 400,
                decoration: InputDecoration(
                  labelText: headSupervisorText(context, arabic: 'سبب القرار (بيوصل للعميل)', english: 'Reason (sent to the customer)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              if (_error != null)
                Text(_error!, style: TextStyle(fontSize: 12, color: AppColors.dangerDark)),
            ]),
          ),
          ComplaintSheetActions(
            confirmLabel: headSupervisorText(context, arabic: 'إرسال للمشرف المالي', english: 'Send to finance'),
            confirmIcon: Icons.check_circle_outline,
            busy: _busy,
            onConfirm: _submit,
          ),
        ]),
      ),
    );
  }
}

/// A text sheet (suspend the provider / warning): runs [action] and returns the
/// server message.
Future<String?> showComplaintNoteSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String hint,
  required String confirmLabel,
  required IconData icon,
  required Color iconBackground,
  required Future<String> Function(String note) action,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _NoteSheet(
        title: title,
        subtitle: subtitle,
        hint: hint,
        confirmLabel: confirmLabel,
        icon: icon,
        iconBackground: iconBackground,
        action: action,
      ),
    );

class _NoteSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final String hint;
  final String confirmLabel;
  final IconData icon;
  final Color iconBackground;
  final Future<String> Function(String note) action;
  const _NoteSheet({
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.confirmLabel,
    required this.icon,
    required this.iconBackground,
    required this.action,
  });

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final note = _note.text.trim();
    if (note.length < 3) {
      setState(() => _error = 'اكتب السبب (3 حروف على الأقل)');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await widget.action(note);
      if (!mounted) return;
      Navigator.of(context).pop(message.isEmpty ? 'تم' : message);
    } on ComplaintActionFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ComplaintSheetHeader(
              title: widget.title,
              subtitle: widget.subtitle,
              icon: widget.icon,
              iconBackground: widget.iconBackground,
              enabled: !_busy,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(
                  controller: _note,
                  enabled: !_busy,
                  autofocus: true,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 400,
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                if (_error != null)
                  Text(_error!, style: TextStyle(fontSize: 12, color: AppColors.dangerDark)),
              ]),
            ),
            ComplaintSheetActions(
              confirmLabel: widget.confirmLabel,
              confirmIcon: widget.icon,
              busy: _busy,
              onConfirm: _submit,
            ),
          ]),
        ),
      );
}
