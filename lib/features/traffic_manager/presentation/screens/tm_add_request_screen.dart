import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/extra_areas_editor.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';

/// «طلب إضافة مشرف»: مدير الحركة مبقاش بينشئ حسابات. بيختار نوع المشرف (من
/// الأنواع اللي من اختصاصه) والمناطق المقترحة جوه نطاقه وملاحظة، والطلب بيروح
/// للمدير التنفيذي اللي بينشئ الحساب ويحدد نطاقه. تحت: طلباته اللي بعتها وحالتها.
class TmAddRequestScreen extends StatefulWidget {
  const TmAddRequestScreen({super.key});

  @override
  State<TmAddRequestScreen> createState() => _TmAddRequestScreenState();
}

class _TmAddRequestScreenState extends State<TmAddRequestScreen> {
  TmKindInfo? _info;
  String? _error;
  String? _type;
  final _areas = <int>{};
  final _note = TextEditingController();
  List<Json> _governorates = const [];
  List<Json>? _requests;
  bool _busy = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final info = await TmKindInfo.load(refresh: true);
      final cities = await tmApi.cities();
      final requests = await tmApi.addRequests();
      if (!mounted) return;
      final govIds = info.areaKeys.map(AreaKey.governorate).toSet();
      setState(() {
        _info = info;
        _type ??= info.allowedTypes.isEmpty ? null : info.allowedTypes.first;
        _governorates = cities.fold((_) => const <Json>[], (g) => g.objs('governorates'))
            .where((g) => govIds.isEmpty || govIds.contains(g.integer('id')))
            .toList();
        _requests = requests.fold((_) => const <Json>[], (r) => r);
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  Future<List<Json>> _citiesOf(int governorateId) async {
    final r = await tmApi.cities(governorateId: governorateId);
    return r.fold((f) => throw Exception(f.message), (g) => g.objs('cities'));
  }

  Future<void> _send() async {
    final type = _type;
    if (type == null) return;
    setState(() => _busy = true);
    final ok = await tmRun(
      context,
      () => tmApi.createAddRequest(
        type: type,
        areaKeys: _areas.toList(),
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _sent = true;
        _areas.clear();
        _note.clear();
      }
    });
    if (ok) await _load();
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
        subtitle: tr(context, 'المدير التنفيذي هو اللي بينشئ الحساب ويحدد نطاقه', 'The executive manager creates the account and sets its area'),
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
                            '${info.areasText.isEmpty ? '' : ' · نطاقك: ${info.areasText}'}',
                        'You are ${info.kindAr.isEmpty ? 'a traffic manager' : info.kindAr}'
                            '${info.areasText.isEmpty ? '' : ' · area: ${info.areasText}'}',
                      ),
                    ),
                    OpsCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        OpsLabel(tr(context, 'نوع المشرف', 'Supervisor type'), required: true),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final t in info.allowedTypes)
                            OpsPill(
                              label: tmTypeLabel(context, t),
                              selected: _type == t,
                              onTap: () => setState(() => _type = t),
                            ),
                        ]),
                        const SizedBox(height: 12),
                        OpsField(
                          label: tr(context, 'ملاحظة للمدير التنفيذي', 'Note to the executive manager'),
                          controller: _note,
                          maxLines: 3,
                          hint: tr(context, 'مثلاً: المنطقة فيها ضغط ومحتاجين مشرف تاني', 'e.g. the area is busy and needs another supervisor'),
                        ),
                      ]),
                    ),
                    if (!info.isGeneral && _governorates.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        tr(context, 'المناطق المقترحة (اختياري)', 'Suggested areas (optional)'),
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      ExtraAreasEditor(
                        keys: _areas,
                        primaryGovernorateId: null,
                        governorates: _governorates,
                        loadCities: _citiesOf,
                        enabled: !_busy,
                        onChanged: () => setState(() {}),
                      ),
                    ],
                    if (info.isGeneral)
                      OpsNote(
                        tr(context, 'مشرفين مدير الحركة العام ملهمش نطاق: بيستلموا اللي ملوش مشرف في منطقته.',
                            "The general manager's supervisors have no area: they get what has no supervisor."),
                        margin: const EdgeInsets.only(top: 10),
                      ),
                    const SizedBox(height: 12),
                    OpsButton(
                      label: tr(context, 'ابعت الطلب', 'Send request'),
                      icon: Icons.send_rounded,
                      busy: _busy,
                      onPressed: _type == null || _busy ? null : _send,
                    ),
                    const SizedBox(height: 18),
                    OpsSectionTitle(tr(context, 'طلباتك', 'Your requests')),
                    if (_requests == null || _requests!.isEmpty)
                      OpsEmpty(icon: Icons.outbox_outlined, text: tr(context, 'مفيش طلبات لسه', 'No requests yet'))
                    else
                      for (final r in _requests!) _RequestCard(r: r, onCancel: () => _cancel(r)),
                  ],
                ),
              ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.r, required this.onCancel});

  final Json r;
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
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(r.str('typeAr', tmTypeLabel(context, r.str('type'))),
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          ),
          OpsBadge(label, tone: tone),
        ]),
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
