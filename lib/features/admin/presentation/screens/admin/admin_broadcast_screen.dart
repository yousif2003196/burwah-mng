import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';

/// Notifications center (admin only), on the server (`api/Admin/broadcast`):
/// a real notification (inbox + push) to all supervisors, the traffic
/// managers, the executive managers, the whole staff, or one account found by
/// name / phone / email. Frozen and deleted accounts are skipped. The recent
/// sends come from the server's audit log.
class AdminBroadcastScreen extends StatefulWidget {
  const AdminBroadcastScreen({super.key});

  @override
  State<AdminBroadcastScreen> createState() => _AdminBroadcastScreenState();
}

class _AdminBroadcastScreenState extends State<AdminBroadcastScreen> {
  static const _base = 'api/Admin/broadcast';
  OpsApi get _api => sl<OpsApi>();

  final _title = TextEditingController();
  final _body = TextEditingController();
  final _search = TextEditingController();

  List<Map<String, dynamic>> _targets = const [];
  List<Map<String, dynamic>> _history = const [];
  List<Map<String, dynamic>> _found = const [];
  Map<String, dynamic>? _picked;
  int _target = 0; // index in _targets; _targets.length = one account
  bool _loading = true;
  bool _searching = false;
  bool _sending = false;
  String? _error;
  Timer? _debounce;

  bool get _single => _target >= _targets.length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _title.dispose();
    _body.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _targets.isEmpty;
      _error = null;
    });
    final targets = await OpsApi.guard(() async => asJsonList(await _api.get('$_base/targets')));
    final history = await OpsApi.guard(() async => asJsonList(await _api.get('$_base/history')));
    if (!mounted) return;
    setState(() {
      _loading = false;
      targets.fold((f) => _error = f.message, (list) => _targets = list);
      history.fold((_) {}, (list) => _history = list);
    });
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _runSearch(value.trim()));
  }

  Future<void> _runSearch(String q) async {
    if (q.length < 2) {
      setState(() => _found = const []);
      return;
    }
    setState(() => _searching = true);
    final r = await OpsApi.guard(() async => asJsonList(await _api.get('$_base/accounts', query: {'q': q})));
    if (!mounted) return;
    setState(() {
      _searching = false;
      r.fold((f) => _found = const [], (list) => _found = list);
    });
  }

  Future<void> _send() async {
    if (_sending) return;
    final title = _title.text.trim();
    final body = _body.text.trim();
    if (title.isEmpty || body.isEmpty) {
      AppSnackBar.showWarning(
          context, adminText(context, ar: 'اكتب العنوان ونص الإشعار أولاً', en: 'Enter a title and message first'));
      return;
    }
    if (_single && _picked == null) {
      AppSnackBar.showWarning(context, adminText(context, ar: 'اختار الحساب الأول', en: 'Pick the account first'));
      return;
    }
    final label = _single ? _picked!.str('name') : _targets[_target].str('name');
    final count = _single ? 1 : _targets[_target].integer('count');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(adminText(ctx, ar: 'تأكيد الإرسال', en: 'Confirm')),
        content: Text(adminText(ctx,
            ar: 'هيتبعت «$title» إلى $label ($count حساب). متأكد؟',
            en: '"$title" goes to $label ($count accounts). Send?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(adminText(ctx, ar: 'إلغاء', en: 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(adminText(ctx, ar: 'إرسال', en: 'Send'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _sending = true);
    final r = await OpsApi.guard(() => _api.post(_base, {
          'target': _single ? 'user' : _targets[_target].str('key'),
          if (_single) 'userId': _picked!.integer('id'),
          'title': title,
          'message': body,
        }));
    if (!mounted) return;
    setState(() => _sending = false);
    r.fold(
      (f) => AppSnackBar.showError(context, f.message),
      (res) {
        AppSnackBar.showSuccess(
            context, res.message.isNotEmpty ? res.message : adminText(context, ar: 'اتبعت', en: 'Sent'));
        _title.clear();
        _body.clear();
        _load();
      },
    );
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
      );

  static String _time(DateTime? at) {
    if (at == null) return '';
    final l = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}/${two(l.month)}/${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0.5,
        title: Text(
          adminText(context, ar: 'مركز الإشعارات والبث', en: 'Notification center'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.danger)),
                    const SizedBox(height: 10),
                    TextButton(onPressed: _load, child: Text(adminText(context, ar: 'إعادة المحاولة', en: 'Retry'))),
                  ]),
                )
              : RefreshIndicator(onRefresh: _load, child: AdminPage(children: _content(context))),
    );
  }

  List<Widget> _content(BuildContext context) => [
        AdminFilterBar(
          labels: [
            for (final t in _targets) '${t.str('name')} (${t.integer('count')})',
            adminText(context, ar: 'حساب محدد', en: 'One account'),
          ],
          selected: _target,
          onSelected: (i) => setState(() => _target = i),
        ),
        const SizedBox(height: 14),
        if (_single) ...[
          if (_picked != null)
            AdminListRow(
              icon: Icons.person_pin_outlined,
              color: AppColors.successDark,
              title: _picked!.str('name'),
              subtitle: [_picked!.str('role'), _picked!.str('phone')].where((s) => s.isNotEmpty).join(' • '),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() => _picked = null),
              ),
            )
          else ...[
            TextField(
              controller: _search,
              onChanged: _onSearch,
              decoration: _decoration(adminText(context, ar: 'دوّر بالاسم أو الموبايل أو الإيميل', en: 'Search name, phone or email'))
                  .copyWith(suffixIcon: _searching ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))) : const Icon(Icons.search)),
            ),
            const SizedBox(height: 8),
            for (final a in _found) ...[
              AdminListRow(
                icon: Icons.person_outline,
                color: a.flag('frozen') ? AppColors.textMuted : AppColors.info,
                title: a.str('name'),
                subtitle: [
                  a.str('role'),
                  a.str('phone'),
                  if (a.flag('frozen')) adminText(context, ar: 'مجمّد', en: 'Frozen'),
                ].where((s) => s.isNotEmpty).join(' • '),
                onTap: () => setState(() {
                  _picked = a;
                  _found = const [];
                  _search.clear();
                }),
              ),
              const SizedBox(height: 6),
            ],
          ],
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _title,
          maxLength: 120,
          decoration: _decoration(adminText(context, ar: 'عنوان الإشعار', en: 'Title')),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _body,
          minLines: 4,
          maxLines: 6,
          maxLength: 1000,
          decoration: _decoration(adminText(context, ar: 'نص الإشعار', en: 'Message')),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _sending ? null : _send,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const MotionIcon(Icons.send_rounded),
            label: Text(
              adminText(context, ar: 'إرسال الإشعار', en: 'Send notification'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        if (_history.isNotEmpty) ...[
          AdminSectionTitle(
            icon: Icons.history_rounded,
            title: adminText(context, ar: 'آخر الإرسالات', en: 'Recent sends'),
            trailing: '${_history.length}',
          ),
          for (final h in _history) ...[
            AdminListRow(
              icon: Icons.check_circle_outline,
              color: AppColors.successDark,
              title: h.str('subject'),
              subtitle: [_time(h.date('createdAt')), h.str('details')].where((s) => s.isNotEmpty).join(' • '),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ];
}
