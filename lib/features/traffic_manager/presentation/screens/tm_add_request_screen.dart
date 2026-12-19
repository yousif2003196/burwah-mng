import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_add_supervisor_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';

/// «طلب إضافة مشرف»: مدير الحركة بيدخل بيانات المشرف كاملة (الاسم، الموبايل، الإيميل، كلمة المرور اللي
/// بيحددها، النطاق في أي محافظة، والصلاحيات) في [TmAddSupervisorScreen]، والطلب بيروح للمدير التنفيذي
/// يوافق (فالحساب بيتعمل بيها على طول) أو يرفض. هنا: زرار الطلب الجديد، وطلباته اللي بعتها وحالتها.
class TmAddRequestScreen extends StatefulWidget {
  const TmAddRequestScreen({super.key, this.focusId});

  /// The request a notification pointed at: it comes first and is outlined.
  final int? focusId;

  @override
  State<TmAddRequestScreen> createState() => _TmAddRequestScreenState();
}

class _TmAddRequestScreenState extends State<TmAddRequestScreen> {
  TmKindInfo? _info;
  String? _error;
  List<Json>? _requests;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final info = await TmKindInfo.load(refresh: true);
      final requests = await tmApi.addRequests();
      if (!mounted) return;
      setState(() {
        _info = info;
        _requests = focusFirst(requests.fold((_) => const <Json>[], (r) => r), widget.focusId, (r) => r.integer('id'));
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _newRequest(TmKindInfo info) async {
    final ok = await pushPage<bool>(
      context,
      TmAddSupervisorScreen(allowedTypes: info.allowedTypes, isGeneral: info.isGeneral),
    );
    if (ok == true && mounted) {
      _sent = true;
      await _load();
    }
  }

  Future<void> _cancel(Json r) async {
    final ok = await tmRun(context, () => tmApi.cancelAddRequest(r.integer('id')));
    if (ok && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_sent);
      },
      child: OpsPage(
        title: tr(context, 'طلب إضافة مشرف', 'Request a supervisor'),
        subtitle: tr(context, 'بتدخل بيانات المشرف كاملة، والمدير التنفيذي يوافق أو يرفض',
            'You enter the full data; the executive manager approves or rejects'),
        body: info == null
            ? (_error != null
                ? OpsErrorView(message: _error!, onRetry: _load)
                : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 40),
                  children: [
                    OpsNote(
                      tr(
                        context,
                        'إنت ${info.kindAr.isEmpty ? 'مدير حركة' : info.kindAr}'
                            '${info.areasText.isEmpty ? '' : ' · بتغطي بمشرفينك: ${supervisorAreasShort(info.areasText)}'}'
                            '. لما المدير التنفيذي يوافق، الحساب بيتعمل بالبيانات وكلمة المرور اللي حددتها ويبقى من فريقك.',
                        'You are ${info.kindAr.isEmpty ? 'a traffic manager' : info.kindAr}'
                            '${info.areasText.isEmpty ? '' : ' · covering through your supervisors: ${supervisorAreasShort(info.areasText, arabic: false)}'}'
                            '. Once approved, the account is created with your data and password and joins your team.',
                      ),
                    ),
                    OpsButton(
                      label: tr(context, 'طلب إضافة مشرف جديد', 'New supervisor request'),
                      icon: Icons.person_add_alt_1_outlined,
                      onPressed: info.allowedTypes.isEmpty ? null : () => _newRequest(info),
                    ),
                    const SizedBox(height: 18),
                    OpsSectionTitle(tr(context, 'طلباتك', 'Your requests')),
                    if (_requests == null || _requests!.isEmpty)
                      OpsEmpty(icon: Icons.outbox_outlined, text: tr(context, 'مفيش طلبات لسه', 'No requests yet'))
                    else
                      for (final r in _requests!)
                        _RequestCard(r: r, onCancel: () => _cancel(r), focused: widget.focusId != null && r.integer('id') == widget.focusId),
                  ],
                ),
              ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.r, required this.onCancel, this.focused = false});

  final Json r;
  final bool focused;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final status = r.str('status');
    final (label, tone) = switch (status) {
      'approved' => (tr(context, 'اتضاف', 'Added'), OpsTone.success),
      'rejected' => (tr(context, 'مرفوض', 'Rejected'), OpsTone.danger),
      'cancelled' => (tr(context, 'اتلغى', 'Cancelled'), OpsTone.neutral),
      _ => (tr(context, 'مستني المدير التنفيذي', 'Waiting'), OpsTone.warning),
    };
    return OpsCard(
      focused: focused,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(r.str('typeAr', tmTypeLabel(context, r.str('type'))),
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          ),
          OpsBadge(label, tone: tone),
        ]),
        if (r.str('fullName').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text([r.str('fullName'), r.str('phone'), r.str('email')].where((x) => x.isNotEmpty).join(' · '),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
          ),
        if (r.str('areasText').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(r.str('areasText'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
        if (r.str('note').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(r.str('note'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
        if (r.str('decisionNote').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(tr(context, 'رد المدير التنفيذي: ${r.str('decisionNote')}', 'Reply: ${r.str('decisionNote')}'),
                style: TextStyle(fontSize: 12, color: AppColors.textPrimary)),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(ago(context, r.date('createdAt')), style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ),
        if (status == 'pending')
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: onCancel,
              icon: const Icon(Icons.close, size: 16),
              label: Text(tr(context, 'إلغاء الطلب', 'Cancel request')),
            ),
          ),
      ]),
    );
  }
}
