import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kinds_api.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_supervisor_form_screen.dart';

/// طلبات إضافة مشرف اللي بيبعتها مديرين الحركة (مبقوش بينشئوا حسابات).
/// الموافقة = المدير التنفيذي بينشئ الحساب ويحدد نطاقه، أو رفض بسبب.
class HeadAddRequestsScreen extends StatefulWidget {
  const HeadAddRequestsScreen({super.key, this.focusId});

  final int? focusId;

  @override
  State<HeadAddRequestsScreen> createState() => _HeadAddRequestsScreenState();
}

class _HeadAddRequestsScreenState extends State<HeadAddRequestsScreen> {
  bool _done = false;
  List<Json> _items = const [];
  int _pending = 0;
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await HeadTmKindsApi.addRequests(_done ? 'done' : 'pending');
      if (!mounted) return;
      setState(() {
        _items = r.items;
        _pending = r.pending;
        _loading = false;
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = serverMessage(e, 'تعذر تحميل الطلبات');
        });
      }
    }
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _approve(Json r) async {
    final id = (r['id'] as num).toInt();
    final managerId = (r['managerId'] as num?)?.toInt() ?? 0;
    setState(() => _busy.add(id));
    try {
      final tm = await HeadTmKindsApi.manager(managerId);
      if (!mounted) return;
      if (tm == null) {
        _toast('مدير الحركة ده مش موجود');
        return;
      }
      final type = '${r['type']}';
      final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => HeadTmSupervisorFormScreen(
          manager: tm,
          types: [type],
          initialType: type,
          addRequestId: id,
          suggestedAreaKeys: (r['areaKeys'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
          requestNote: r['note'] as String?,
        ),
      ));
      if (ok == true) await _load();
    } on Object catch (e) {
      if (mounted) _toast(serverMessage(e, 'تعذر فتح الطلب'));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _reject(Json r) async {
    final id = (r['id'] as num).toInt();
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('رفض الطلب'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'السبب (بيوصل لمدير الحركة)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerDark),
            onPressed: () => Navigator.pop(dialog, controller.text.trim()),
            child: const Text('رفض'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;
    setState(() => _busy.add(id));
    try {
      final message = await HeadTmKindsApi.rejectAddRequest(id, note);
      if (!mounted) return;
      _toast(message.isEmpty ? 'تم رفض الطلب' : message);
      await _load();
    } on Object catch (e) {
      if (mounted) _toast(serverMessage(e, 'تعذر رفض الطلب'));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: const Text('طلبات إضافة مشرف'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text('مستنية ($_pending)')),
                const ButtonSegment(value: true, label: Text('اتاخد فيها قرار')),
              ],
              selected: {_done},
              onSelectionChanged: (s) {
                setState(() => _done = s.first);
                _load();
              },
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null || _items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Text(_error ?? (_done ? 'مفيش طلبات قديمة' : 'مفيش طلبات مستنية'),
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else
              for (final r in _items) _card(r),
          ],
        ),
      ),
    );
  }

  Widget _card(Json r) {
    final id = (r['id'] as num).toInt();
    final status = '${r['status']}';
    final focused = widget.focusId == id;
    String s(String key) {
      final v = r[key];
      return v == null ? '' : '$v'.trim();
    }

    final (label, fg, bg) = switch (status) {
      'approved' => ('اتضاف${s('createdSupervisorName').isEmpty ? '' : ': ${s('createdSupervisorName')}'}', AppColors.successDark, AppColors.successLight),
      'rejected' => ('مرفوض', AppColors.dangerDark, AppColors.dangerLight),
      'cancelled' => ('لغاه مدير الحركة', AppColors.textSecondary, AppColors.surfaceMuted),
      _ => ('مستني', AppColors.warningDark, AppColors.warningLight),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: focused ? AppColors.primaryDark : AppColors.cardBorder, width: focused ? 1.6 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(s('typeAr').isEmpty ? supervisorTypeAr(s('type')) : s('typeAr'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
            child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('من: ${s('managerName')}${s('managerKindAr').isEmpty ? '' : ' (${s('managerKindAr')})'}',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        if (s('areasText').isNotEmpty)
          Text('المناطق المقترحة: ${s('areasText')}', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        if (s('note').isNotEmpty) Text('ملاحظة: ${s('note')}', style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
        if (s('decisionNote').isNotEmpty)
          Text('ردك: ${s('decisionNote')}', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        if (status == 'pending') ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy.contains(id) ? null : () => _approve(r),
                style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
                icon: const Icon(Icons.person_add_alt, size: 18),
                label: const Text('إنشاء الحساب'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: _busy.contains(id) ? null : () => _reject(r),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.dangerDark,
                  side: BorderSide(color: AppColors.dangerDark),
                ),
                child: const Text('رفض'),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}
