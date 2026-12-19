import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_activity_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_add_supervisor_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_flow_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_password_sheet.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_log_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisor_work_screen.dart';

/// Supervisor file (TM_SupDetail.png): header with status and last action,
/// contacts, last 7 days performance, permissions, actions (directive,
/// message, scope/permissions, password, suspend/reactivate, delete request,
/// logout everywhere) and the latest log lines.
class TmSupervisorDetailScreen extends StatefulWidget {
  const TmSupervisorDetailScreen({super.key, required this.supervisorId});
  final int supervisorId;

  @override
  State<TmSupervisorDetailScreen> createState() => _TmSupervisorDetailScreenState();
}

class _TmSupervisorDetailScreenState extends State<TmSupervisorDetailScreen> {
  late final RemoteCubit<Json> _cubit = RemoteCubit<Json>(_load)..load();

  /// الأدمن: الحذف بيتنفّذ على طول (مش طلب).
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    TmKindInfo.load().then((info) {
      if (mounted && info.isAdmin) setState(() => _admin = true);
    }, onError: (_) {});
  }

  /// Detail + first page of the log in one read.
  TmResult<Json> _load() async {
    final detail = await tmApi.supervisor(widget.supervisorId);
    if (detail.isLeft()) return detail;
    final log = await tmApi.supervisorLog(widget.supervisorId);
    return detail.map((d) => <String, dynamic>{
          ...d,
          'recent': log.fold((_) => <Json>[], (l) => l.objs('items').take(4).toList()),
        });
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  int get _id => widget.supervisorId;

  Future<void> _act(TmResult<OpsResult> Function() call) async {
    if (await tmRun(context, call)) _cubit.load();
  }

  Future<void> _message(Json s, {required bool directive}) async {
    final r = await _showTextSheet(
      context,
      title: directive ? tr(context, 'توجيه لـ ${s.str('name')}', 'Directive to ${s.str('name')}') : tr(context, 'رسالة لـ ${s.str('name')}', 'Message to ${s.str('name')}'),
      icon: directive ? Icons.campaign_outlined : Icons.chat_bubble_outline,
      withTitle: !directive,
      label: directive ? tr(context, 'التوجيه', 'Directive') : tr(context, 'الرسالة', 'Message'),
      submit: tr(context, 'إرسال', 'Send'),
    );
    if (r == null || !mounted) return;
    await _act(() => tmApi.message(_id,
        title: directive
            ? (_admin ? tr(context, 'توجيه من الإدارة', 'Directive from the admin') : tr(context, 'توجيه من مدير الحركة', 'Directive from traffic manager'))
            : r.title,
        message: r.text));
  }

  Future<void> _suspend(Json s) async {
    final r = await _showTextSheet(
      context,
      title: tr(context, 'تعليق ${s.str('name')}', 'Suspend ${s.str('name')}'),
      icon: Icons.pause_circle_outline,
      tone: OpsTone.warning,
      durations: true,
      label: tr(context, 'السبب (بيوصل للمشرف)', 'Reason (sent to the supervisor)'),
      submit: tr(context, 'تعليق', 'Suspend'),
    );
    if (r == null || !mounted) return;
    await _act(() => tmApi.suspend(_id, duration: r.duration, message: r.text));
  }

  Future<void> _deleteRequest(Json s) async {
    final r = await _showTextSheet(
      context,
      title: _admin ? tr(context, 'حذف ${s.str('name')}', 'Delete ${s.str('name')}') : tr(context, 'طلب حذف ${s.str('name')}', 'Delete request for ${s.str('name')}'),
      subtitle: _admin
          ? tr(context, 'الحساب هيتقفل ويتحذف على طول', 'The account is closed and deleted right away')
          : tr(context, 'الحذف محتاج موافقة الإدارة', 'Deletion needs admin approval'),
      icon: Icons.delete_outline,
      tone: OpsTone.danger,
      label: tr(context, 'السبب', 'Reason'),
      submit: _admin ? tr(context, 'حذف', 'Delete') : tr(context, 'إرسال الطلب', 'Send request'),
    );
    if (r == null || !mounted) return;
    final deleted = await tmRun(context, () => tmApi.deleteRequest(_id, r.text));
    if (!mounted || !deleted) return;
    // الأدمن: الحساب اتحذف خلاص، فنرجع للقايمة.
    if (_admin) {
      Navigator.of(context).pop();
    } else {
      _cubit.load();
    }
  }

  Future<void> _logoutAll(Json s) async {
    final ok = await showOpsSheet<bool>(
      context,
      (c) => OpsSheetBody(
        title: tr(c, 'تسجيل خروج من كل الأجهزة', 'Log out everywhere'),
        subtitle: s.str('name'),
        icon: Icons.logout,
        iconTone: OpsTone.warning,
        children: [OpsNote(tr(c, 'المشرف هيحتاج يسجّل دخول تاني على كل أجهزته.', 'The supervisor will have to sign in again on every device.'))],
        actions: [OpsButton(label: tr(c, 'تأكيد', 'Confirm'), kind: OpsButtonKind.warning, onPressed: () => Navigator.of(c).pop(true))],
      ),
    );
    if (ok == true) await _act(() => tmApi.logoutAll(_id));
  }

  Future<void> _scope(Json d) async {
    final ok = await pushPage<bool>(context, TmAddSupervisorScreen(supervisor: d.obj('supervisor')));
    if (ok == true) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<Json>, RemoteState<Json>>(
      bloc: _cubit,
      builder: (context, _) {
        final s = _cubit.data?.obj('supervisor');
        return OpsPage(
          title: tr(context, 'ملف المشرف', 'Supervisor file'),
          subtitle: s == null ? null : tmTypeLabel(context, s.str('type')),
          body: OpsRemoteList<Json>(cubit: _cubit, padding: const EdgeInsets.fromLTRB(14, 10, 14, 30), builder: _body),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, Json d) {
    final s = d.obj('supervisor');
    final stats = d.obj('stats');
    final suspension = d.objOrNull('suspension');
    final suspended = s.str('status') == 'suspended';
    final recent = d.objs('recent');
    final enabled = s.strs('permissions').toSet();
    final available = d.objs('availablePermissions');
    final since = s.date('createdAt');
    final small = TextStyle(fontSize: 12, color: onDarkMuted);

    return [
      OpsCard(
        dark: true,
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          OpsAvatar(name: s.str('name'), image: s.strOrNull('image'), size: 56, dot: tmStatusColor(s), dark: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.str('name'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              Text(
                [s.str('areasText').isNotEmpty ? supervisorAreasShort(s.str('areasText'), arabic: isArabic(context)) : tmCities(context, s), if (since != null) tr(context, 'من ${dateOf(since)}', 'since ${dateOf(since)}')].join(' · '),
                style: small,
              ),
              Text(tmStatusText(context, s), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: tmStatusColor(s))),
            ]),
          ),
        ]),
      ),
      if (suspended)
        OpsNote(
          [
            tmSuspensionText(context, suspension?.date('until')),
            if (suspension?.strOrNull('byName') != null) tr(context, 'بواسطة ${suspension!.str('byName')}', 'by ${suspension!.str('byName')}'),
            if (suspension?.strOrNull('message') != null) suspension!.str('message'),
          ].join(' · '),
          tone: OpsTone.warning,
        ),
      OpsCard(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(child: OpsInfo(tr(context, 'التليفون', 'Phone'), s.str('phone', '—'))),
          Expanded(child: OpsInfo(tr(context, 'الإيميل', 'Email'), s.str('email', '—'))),
        ]),
      ),
      // نطاق المشرف كله: كل محافظة ومدنها.
      SupervisorAreasDetails(s.str('areasText'), fallback: tmCities(context, s), margin: const EdgeInsets.only(top: 10)),
      const SizedBox(height: 10),
      OpsSectionTitle(tr(context, 'الأداء · آخر 7 أيام', 'Performance · last 7 days')),
      OpsStatsRow(tiles: [
        OpsStatTile(value: '${stats.integer('week')}', label: tr(context, 'قرار', 'Decisions'), highlighted: true),
        OpsStatTile(value: '${stats.integer('today')}', label: tr(context, 'النهارده', 'Today')),
        OpsStatTile(value: '${stats.integer('rejectedWeek')}', label: tr(context, 'رفض', 'Rejected'), color: AppColors.danger),
        OpsStatTile(value: '${stats.dbl('rejectRate').toStringAsFixed(0)}%', label: tr(context, 'نسبة الرفض', 'Reject rate')),
      ]),
      const SizedBox(height: 12),
      OpsCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpsSectionTitle(
            tr(context, 'الصلاحيات', 'Permissions'),
            trailing: Text(tr(context, '${enabled.length} من ${available.length}', '${enabled.length} of ${available.length}'),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in available)
              OpsBadge(
                isArabic(context) ? p.str('label') : tmPermissionLabel(context, p.str('key')),
                tone: enabled.contains(p.str('key')) ? OpsTone.success : OpsTone.neutral,
              ),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      OpsButtonRow(children: [
        OpsButton(label: tr(context, 'توجيه', 'Directive'), kind: OpsButtonKind.tonal, onPressed: () => _message(s, directive: true)),
        OpsButton(label: tr(context, 'رسالة', 'Message'), kind: OpsButtonKind.tonal, onPressed: () => _message(s, directive: false)),
        OpsButton(label: tr(context, 'المدن والصلاحيات', 'Cities & permissions'), kind: OpsButtonKind.tonal, onPressed: () => _scope(d)),
      ]),
      const SizedBox(height: 8),
      OpsButtonRow(children: [
        OpsButton(
          label: tr(context, 'كلمة المرور', 'Password'),
          kind: OpsButtonKind.outline,
          onPressed: () async {
            final ok = await showTmPasswordSheet(context, supervisorId: _id, name: s.str('name'));
            if (ok == true) _cubit.load();
          },
        ),
        suspended
            ? OpsButton(label: tr(context, 'إعادة تفعيل', 'Reactivate'), kind: OpsButtonKind.primary, onPressed: () => _act(() => tmApi.reactivate(_id)))
            : OpsButton(label: tr(context, 'تعليق', 'Suspend'), kind: OpsButtonKind.warning, onPressed: () => _suspend(s)),
        OpsButton(
            label: _admin ? tr(context, 'حذف', 'Delete') : tr(context, 'طلب حذف', 'Delete request'),
            kind: OpsButtonKind.danger,
            onPressed: () => _deleteRequest(s)),
      ]),
      const SizedBox(height: 8),
      OpsButton(label: tr(context, 'تسجيل خروج من كل الأجهزة', 'Log out everywhere'), icon: Icons.logout, kind: OpsButtonKind.outline, onPressed: () => _logoutAll(s)),
      const SizedBox(height: 8),
      OpsButton(
        label: tr(context, 'تقرير شغله (المتعلّق والمقبول والمرفوض)', 'Work report (waiting, approved, rejected)'),
        icon: Icons.assessment_outlined,
        kind: OpsButtonKind.primary,
        onPressed: () => pushPage<void>(context, TmSupervisorWorkScreen(supervisorId: _id, name: s.str('name'))),
      ),
      const SizedBox(height: 8),
      OpsButtonRow(children: [
        OpsButton(
          label: tr(context, 'كل قراراته', 'All decisions'),
          icon: Icons.timeline_outlined,
          kind: OpsButtonKind.tonal,
          onPressed: () => pushPage<void>(context, TmActivityScreen(supervisorId: _id, supervisorName: s.str('name'))),
        ),
        OpsButton(
          label: tr(context, 'مجرى سير عمله', 'His workflow'),
          icon: Icons.account_tree_outlined,
          kind: OpsButtonKind.tonal,
          onPressed: () => pushPage<void>(context, TmFlowScreen(supervisorId: _id, supervisorName: s.str('name'))),
        ),
      ]),
      const SizedBox(height: 14),
      OpsCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpsSectionTitle(
            tr(context, 'سجل الإجراءات', 'Action log'),
            trailing: TextButton(
              onPressed: () => pushPage<void>(context, TmSupervisorLogScreen(supervisorId: _id, name: s.str('name'))),
              child: Text(tr(context, 'السجل الكامل', 'Full log')),
            ),
          ),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(tr(context, 'مفيش إجراءات لسه', 'No actions yet'), style: TextStyle(color: AppColors.textMuted)),
            ),
          for (final l in recent) TmLogLine(item: l),
        ]),
      ),
    ];
  }
}

/// Result of [_showTextSheet].
typedef _TextResult = ({String title, String text, String? duration});

Future<_TextResult?> _showTextSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required IconData icon,
  OpsTone tone = OpsTone.info,
  required String label,
  required String submit,
  bool withTitle = false,
  bool durations = false,
}) =>
    showOpsSheet<_TextResult>(
      context,
      (_) => _TextSheet(title: title, subtitle: subtitle, icon: icon, tone: tone, label: label, submit: submit, withTitle: withTitle, durations: durations),
    );

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.tone,
    required this.label,
    required this.submit,
    required this.withTitle,
    required this.durations,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final OpsTone tone;
  final String label;
  final String submit;
  final bool withTitle;
  final bool durations;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  String? _duration = '24 ساعة';

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Values are the Arabic text the server parses (TrafficOps.SuspensionEnd).
    final durations = {
      '24 ساعة': tr(context, '24 ساعة', '24 hours'),
      '3 أيام': tr(context, '3 أيام', '3 days'),
      'أسبوع': tr(context, 'أسبوع', 'A week'),
      '': tr(context, 'لحين إشعار آخر', 'Until further notice'),
    };
    return OpsSheetBody(
      title: widget.title,
      subtitle: widget.subtitle,
      icon: widget.icon,
      iconTone: widget.tone,
      children: [
        if (widget.durations) ...[
          OpsLabel(tr(context, 'المدة', 'Duration'), required: true),
          OpsChoiceWrap(
            options: durations.values.toList(),
            isSelected: (v) => durations[_duration ?? ''] == v,
            onTap: (v) => setState(() => _duration = durations.entries.firstWhere((e) => e.value == v).key),
          ),
          const SizedBox(height: 12),
        ],
        if (widget.withTitle) OpsField(label: tr(context, 'العنوان', 'Title'), controller: _title),
        OpsField(label: widget.label, controller: _text, maxLines: 4, required: true, onChanged: (_) => setState(() {})),
      ],
      actions: [
        OpsButton(
          label: widget.submit,
          kind: widget.tone == OpsTone.danger ? OpsButtonKind.dangerSolid : (widget.tone == OpsTone.warning ? OpsButtonKind.warning : OpsButtonKind.primary),
          onPressed: _text.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop((
                    title: _title.text.trim(),
                    text: _text.text.trim(),
                    duration: (_duration ?? '').isEmpty ? null : _duration,
                  )),
        ),
      ],
    );
  }
}
