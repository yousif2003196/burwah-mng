import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kinds_api.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_supervisor_form_screen.dart';

/// طلبات إضافة مشرف اللي بيبعتها مديرين الحركة (مبقوش بينشئوا حسابات).
/// الطلب الجديد فيه بيانات المشرف كاملة (الاسم، الموبايل، الإيميل، النطاق، الصلاحيات، وكلمة مرور متشفّرة):
/// الموافقة بتنشئ الحساب بيها على طول. الطلب القديم من غير بيانات: المدير التنفيذي بيكملها في الفورم. أو رفض بسبب.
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

  /// A request with the full data: one tap creates the account (a shared city asks first).
  Future<void> _approveAsIs(Json r) async {
    final id = (r['id'] as num).toInt();
    final name = '${r['fullName'] ?? ''}'.trim();
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('الموافقة وإنشاء الحساب'),
        content: Text('هيتعمل حساب $name بالبيانات وكلمة المرور اللي مدير الحركة حددها، ويبقى من فريقه.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('موافقة')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy.add(id));
    try {
      String message;
      try {
        message = await HeadTmKindsApi.approveAddRequestAsIs(id);
      } on Object catch (e) {
        if (!isSharedCityConflict(e) || !mounted) rethrow;
        final share = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('خد بالك'),
            content: Text(serverMessage(e, 'فيه مدن عليها مشرف من نفس النوع')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('رجوع')),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('أيوه، أكتر من مشرف')),
            ],
          ),
        );
        if (share != true) return;
        message = await HeadTmKindsApi.approveAddRequestAsIs(id, allowShared: true);
      }
      if (!mounted) return;
      _toast(message.isEmpty ? 'تم إنشاء حساب المشرف' : message);
      await _load();
    } on Object catch (e) {
      if (mounted) _toast(serverMessage(e, 'تعذر إنشاء الحساب'));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _approve(Json r) async {
    if (r['hasDetails'] == true) return _approveAsIs(r);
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
    // Disposed after the dialog's closing animation, which still uses it.
    Future<void>.delayed(const Duration(milliseconds: 600), controller.dispose);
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
        if (s('fullName').isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s('fullName'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink)),
              if (s('phone').isNotEmpty) Text('موبايل: ${s('phone')}', textDirection: TextDirection.rtl, style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
              if (s('email').isNotEmpty) Text('إيميل: ${s('email')}', style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
              if (s('governorate').isNotEmpty) Text('المحافظة: ${s('governorate')}', style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
              if (r['permissions'] is List && (r['permissions'] as List).isNotEmpty)
                Text('الصلاحيات: ${(r['permissions'] as List).length}', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              if (r['allowShared'] == true)
                Text('مدير الحركة موافق إنه يبقى في مدن عليها مشرف تاني من نفس النوع',
                    style: TextStyle(fontSize: 12, color: AppColors.warningDark)),
              Text('كلمة المرور حددها مدير الحركة (متشفّرة)', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            ]),
          ),
        ],
        if (s('areasText').isNotEmpty)
          Text(r['hasDetails'] == true ? 'النطاق: ${s('areasText')}' : 'المناطق المقترحة: ${s('areasText')}',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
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
                label: Text(r['hasDetails'] == true ? 'موافقة' : 'إنشاء الحساب'),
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
