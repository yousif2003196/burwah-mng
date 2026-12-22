import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart' show CodOrderDetailsScreen;
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_order_review_screen.dart' show CourierOrderReviewDetailsScreen;
import 'package:barwah_app/features/head_supervisor/presentation/screens/escalation_details_screen.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_requests_common.dart';

/// Complaints tab (TM_Complaints.png): complaints against the manager's
/// supervisors (summon, suspend the supervisor, resolve, escalate to the head
/// supervisor) and his supervisors' escalations (reply, resolve, return,
/// escalate to the head supervisor).
class TmComplaintsScreen extends StatefulWidget {
  const TmComplaintsScreen({super.key, this.onOpenCount, this.focusEscalation = false, this.focusId});

  /// From a notification: [focusId] is an escalation (true) or a complaint (false).
  final bool focusEscalation;

  /// The complaint or escalation a notification pointed at: its tab opens, and
  /// it comes first, outlined.
  final int? focusId;

  /// Open complaints + pending escalations, for the tab badge.
  final ValueChanged<int>? onOpenCount;

  @override
  State<TmComplaintsScreen> createState() => _TmComplaintsScreenState();
}

class _TmComplaintsScreenState extends State<TmComplaintsScreen> {
  /// against | escalations
  late String _tab = widget.focusId != null && widget.focusEscalation ? 'escalations' : 'against';

  /// open | closed | all
  late String _status = widget.focusId != null ? 'all' : 'open';
  Json _counts = const {};
  late final RemoteCubit<Json> _cubit = RemoteCubit<Json>(_loader)..load();

  TmResult<Json> _loader() async {
    final result = await tmApi.complaints(tab: _tab, status: _status);
    result.fold((_) {}, (data) {
      final counts = data.obj('counts');
      widget.onOpenCount?.call(counts.integer('total'));
      if (mounted) setState(() => _counts = counts);
    });
    return result;
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set({String? tab, String? status}) {
    setState(() {
      if (tab != null) _tab = tab;
      if (status != null) _status = status;
    });
    _cubit.load();
  }

  // ───────────── complaint actions ─────────────

  Future<void> _complaint(Json c, String action) async {
    final (title, label, confirm, min, kind) = switch (action) {
      'summon' => (
          tr(context, 'استدعاء ${c.str('supervisorName')}', 'Summon ${c.str('supervisorName')}'),
          tr(context, 'المطلوب منه (اختياري)', 'What you need from them (optional)'),
          tr(context, 'استدعاء', 'Summon'),
          0,
          OpsButtonKind.primary,
        ),
      'reply' => (
          tr(context, 'رد على صاحب الشكوى', 'Reply to the complainant'),
          tr(context, 'الرد', 'Reply'),
          tr(context, 'إرسال', 'Send'),
          2,
          OpsButtonKind.primary,
        ),
      'forward' => (
          tr(context, 'تصعيد للمدير التنفيذي', 'Escalate to the head supervisor'),
          tr(context, 'سبب التصعيد', 'Reason'),
          tr(context, 'تصعيد', 'Escalate'),
          5,
          OpsButtonKind.warning,
        ),
      _ => (
          tr(context, 'حل الشكوى', 'Resolve the complaint'),
          tr(context, 'القرار (بيوصل لصاحب الشكوى وللمشرف)', 'Decision (sent to both sides)'),
          tr(context, 'حل', 'Resolve'),
          0,
          OpsButtonKind.primary,
        ),
    };
    final text = await askTmText(context,
        title: title, subtitle: c.str('title'), label: label, confirm: confirm, minLength: min, kind: kind);
    if (text == null || !mounted) return;
    final ok = await tmRun(context, () => tmApi.complaintAction(c.integer('id'), action, text));
    if (ok) _cubit.load();
  }

  Future<void> _suspend(Json c) async {
    final id = c.intOrNull('supervisorId');
    if (id == null) return;
    final result = await showOpsSheet<(String?, String)>(context, (_) => _SuspendSheet(name: c.str('supervisorName')));
    if (result == null || !mounted) return;
    final ok = await tmRun(context, () => tmApi.suspend(id, duration: result.$1, message: result.$2));
    if (ok) _cubit.load();
  }

  // ───────────── escalation actions ─────────────

  /// تصعيد طلب كاش أو مراجعة طلب مندوب: القرار بيتاخد من الطلب نفسه.
  Widget? _orderPage(Json e) {
    final id = int.tryParse(e.str('refKey').replaceFirst('ORD-', ''));
    if (id == null) return null;
    return switch (e.str('escalationKind')) {
      'cod_approval' => CodOrderDetailsScreen(orderId: id),
      'courier_review' => CourierOrderReviewDetailsScreen(orderId: id, canSupervise: true, canFinance: false),
      _ => null,
    };
  }

  Future<void> _openOrder(Widget page) async {
    await pushPage<bool>(context, page);
    if (mounted) _cubit.load();
  }

  /// صفحة التصعيد نفسه: الموضوع بصوره وبياناته وأطرافه وخط سيره، وقرارات مدير الحركة تحته.
  Future<void> _openDetails(Json e) async {
    final changed = await pushPage<bool>(
      context,
      EscalationDetailsScreen(
        id: e.integer('id'),
        actions: [
          if (e.str('state') == 'pending') ...[
            // الكاش ومراجعة طلب المندوب بيتقرر فيهم من صفحة الطلب، مش بـ«حل».
            if (_orderPage(e) == null)
              EscalationAction(label: tr(context, 'حل', 'Resolve'), run: () => _escalation(e, 'resolve')),
            EscalationAction(
                label: tr(context, 'إرجاع للمشرف', 'Return to the supervisor'),
                kind: OpsButtonKind.outline,
                run: () => _escalation(e, 'return')),
            EscalationAction(
                label: tr(context, 'تصعيد للمدير التنفيذي', 'Escalate to the head supervisor'),
                kind: OpsButtonKind.warning,
                run: () => _escalation(e, 'forward')),
          ],
        ],
      ),
    );
    if (changed == true && mounted) _cubit.load();
  }

  Future<bool> _escalation(Json e, String action) async {
    final (title, label, confirm, min, kind) = switch (action) {
      'reply' => (
          tr(context, 'رد على المشرف', 'Reply to the supervisor'),
          tr(context, 'الرد (التصعيد يفضل مفتوح)', 'Reply (the escalation stays open)'),
          tr(context, 'إرسال', 'Send'),
          2,
          OpsButtonKind.primary,
        ),
      'return' => (
          tr(context, 'إرجاع للمشرف', 'Return to the supervisor'),
          tr(context, 'توجيهك للمشرف', 'Your instruction'),
          tr(context, 'إرجاع', 'Return'),
          3,
          OpsButtonKind.tonal,
        ),
      'forward' => (
          tr(context, 'تصعيد للمدير التنفيذي', 'Escalate to the head supervisor'),
          tr(context, 'سبب التصعيد', 'Reason'),
          tr(context, 'تصعيد', 'Escalate'),
          5,
          OpsButtonKind.warning,
        ),
      _ => (
          tr(context, 'حسم التصعيد', 'Resolve the escalation'),
          tr(context, 'قرارك', 'Your decision'),
          tr(context, 'حل', 'Resolve'),
          3,
          OpsButtonKind.primary,
        ),
    };
    final text = await askTmText(context,
        title: title, subtitle: e.str('title'), label: label, confirm: confirm, minLength: min, kind: kind);
    if (text == null || !mounted) return false;
    final ok = await tmRun(context, () => tmApi.escalationAction(e.integer('id'), action, text));
    if (ok) _cubit.load();
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    String withCount(String label, String key) => _counts.containsKey(key) ? '$label · ${_counts.integer(key)}' : label;
    return OpsRemoteList<Json>(
      cubit: _cubit,
      header: [
        OpsSegmented(
          labels: [
            withCount(tr(context, 'شكاوى ضد المشرفين', 'Against supervisors'), 'against'),
            withCount(tr(context, 'تصعيدات المشرفين', 'Escalations'), 'escalations'),
          ],
          index: _tab == 'against' ? 0 : 1,
          onChanged: (i) => _set(tab: i == 0 ? 'against' : 'escalations'),
        ),
        const SizedBox(height: 12),
        OpsChips(chips: [
          OpsChipData(tr(context, 'مفتوحة', 'Open'), selected: _status == 'open', onTap: () => _set(status: 'open')),
          OpsChipData(tr(context, 'مقفولة', 'Closed'), selected: _status == 'closed', onTap: () => _set(status: 'closed')),
          OpsChipData(tr(context, 'الكل', 'All'), selected: _status == 'all', onTap: () => _set(status: 'all')),
        ]),
      ],
      builder: (context, data) {
        final items = data.objs('items');
        if (items.isEmpty) {
          return [
            OpsEmpty(
              icon: Icons.verified_user_outlined,
              text: _tab == 'against'
                  ? tr(context, 'مفيش شكاوى ضد مشرفينك', 'No complaints against your supervisors')
                  : tr(context, 'مفيش تصعيدات', 'No escalations'),
            ),
          ];
        }
        final focused = _tab == (widget.focusEscalation ? 'escalations' : 'against') ? widget.focusId : null;
        return [
          for (final i in focusFirst(items, focused, (j) => j.integer('id')))
            _tab == 'against'
                ? _complaintCard(context, i, focused: focused != null && i.integer('id') == focused)
                : _escalationCard(context, i, focused: focused != null && i.integer('id') == focused),
        ];
      },
    );
  }

  Widget _complaintCard(BuildContext context, Json c, {bool focused = false}) {
    final priority = c.str('priority');
    final state = c.str('state');
    final open = state == 'new' || state == 'following';
    final supType = c.strOrNull('supervisorType');
    return OpsCard(
      focused: focused,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (priority == 'urgent') OpsBadge(tr(context, 'عاجلة', 'Urgent'), tone: OpsTone.danger),
          if (priority == 'high') OpsBadge(tr(context, 'مهمة', 'High'), tone: OpsTone.warning),
          if (supType != null)
            OpsBadge(tr(context, 'ضد مشرف ${tmTypeLabel(context, supType)}', 'Against ${tmTypeLabel(context, supType)} supervisor'),
                tone: OpsTone.info),
          if (!open) OpsBadge(_stateLabel(context, state), tone: state == 'resolved' ? OpsTone.success : OpsTone.neutral),
        ]),
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(ago(context, c.date('createdAt')), style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ),
        Text(c.str('title'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: AppColors.ink)),
        if (c.str('description').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(c.str('description'), style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ),
        const SizedBox(height: 6),
        Text(
          [
            '${tr(context, 'من', 'From')}: ${c.str('complainantName', '—')}',
            '${tr(context, 'ضد', 'Against')}: ${c.str('supervisorName', '—')}',
            c.str('code'),
            if (c.intOrNull('orderId') != null) tr(context, 'طلب #${c.integer('orderId')}', 'Order #${c.integer('orderId')}'),
          ].join(' · '),
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        if (c.str('resolution').isNotEmpty) ...[
          const SizedBox(height: 6),
          TmReasonBox(who: tr(context, 'القرار', 'Decision'), reason: c.str('resolution')),
        ],
        if (open) ...[
          const SizedBox(height: 10),
          OpsButtonRow(children: [
            OpsButton(label: tr(context, 'استدعاء المشرف', 'Summon'), kind: OpsButtonKind.tonal, onPressed: () => _complaint(c, 'summon')),
            OpsButton(label: tr(context, 'رد', 'Reply'), kind: OpsButtonKind.tonal, onPressed: () => _complaint(c, 'reply')),
            OpsButton(label: tr(context, 'حل', 'Resolve'), onPressed: () => _complaint(c, 'resolve')),
          ]),
          const SizedBox(height: 8),
          OpsButtonRow(children: [
            OpsButton(
              label: tr(context, 'تعليق المشرف', 'Suspend supervisor'),
              kind: OpsButtonKind.warning,
              onPressed: c.intOrNull('supervisorId') == null ? null : () => _suspend(c),
            ),
            OpsButton(
              label: tr(context, 'تصعيد للمدير التنفيذي', 'Escalate'),
              kind: OpsButtonKind.outline,
              onPressed: () => _complaint(c, 'forward'),
            ),
          ]),
        ],
      ]),
    );
  }

  Widget _escalationCard(BuildContext context, Json e, {bool focused = false}) {
    final state = e.str('state');
    final pending = state == 'pending';
    final type = e.strOrNull('type');
    final order = _orderPage(e);
    final from = type != null ? tmTypeLabel(context, type) : e.str('departmentName');
    return OpsCard(
      focused: focused,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(tr(context, 'من مشرف $from', 'From $from supervisor'), tone: OpsTone.info),
          if (!pending) ...[
            const SizedBox(width: 6),
            OpsBadge(_stateLabel(context, state), tone: state == 'resolved' ? OpsTone.success : OpsTone.neutral),
          ],
          const Spacer(),
          Text(ago(context, e.date('createdAt')), style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ]),
        const SizedBox(height: 8),
        Text(e.str('title'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: AppColors.ink)),
        if (e.str('reason').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(e.str('reason'), style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ),
        const SizedBox(height: 6),
        Text(
          [e.str('supervisorName', '—'), if (e.str('refKey').isNotEmpty) e.str('refKey')].join(' · '),
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        if (e.str('decisionNote').isNotEmpty) ...[
          const SizedBox(height: 6),
          TmReasonBox(who: tr(context, 'القرار', 'Decision'), reason: e.str('decisionNote')),
        ],
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OpsButton(
            label: tr(context, 'عرض التفاصيل وخط السير', 'View details and path'),
            icon: Icons.description_outlined,
            kind: OpsButtonKind.outline,
            onPressed: () => _openDetails(e),
          ),
        ),
        if (pending) ...[
          const SizedBox(height: 8),
          OpsButtonRow(children: [
            OpsButton(label: tr(context, 'رد على المشرف', 'Reply'), kind: OpsButtonKind.tonal, onPressed: () => _escalation(e, 'reply')),
            order != null
                ? OpsButton(label: tr(context, 'افتح الطلب وقرر', 'Open & decide'), onPressed: () => _openOrder(order))
                : OpsButton(label: tr(context, 'حل', 'Resolve'), onPressed: () => _escalation(e, 'resolve')),
          ]),
          const SizedBox(height: 8),
          OpsButtonRow(children: [
            OpsButton(label: tr(context, 'إرجاع له', 'Return'), kind: OpsButtonKind.outline, onPressed: () => _escalation(e, 'return')),
            OpsButton(
              label: tr(context, 'تصعيد للمدير التنفيذي', 'Escalate'),
              kind: OpsButtonKind.warning,
              onPressed: () => _escalation(e, 'forward'),
            ),
          ]),
        ],
      ]),
    );
  }

  static String _stateLabel(BuildContext context, String state) => switch (state) {
        'resolved' => tr(context, 'اتحلّت', 'Resolved'),
        'forwarded' => tr(context, 'اتصعّدت للمدير التنفيذي', 'Sent to head supervisor'),
        'admin' => tr(context, 'عند الإدارة', 'With admin'),
        'returned' => tr(context, 'اترجّعت للمشرف', 'Returned'),
        'following' => tr(context, 'متابعة', 'Following'),
        'new' => tr(context, 'جديدة', 'New'),
        'pending' => tr(context, 'مستنية قرارك', 'Awaiting you'),
        _ => state,
      };
}

/// Suspend a supervisor from a complaint: duration + message.
class _SuspendSheet extends StatefulWidget {
  const _SuspendSheet({required this.name});
  final String name;

  @override
  State<_SuspendSheet> createState() => _SuspendSheetState();
}

class _SuspendSheetState extends State<_SuspendSheet> {
  String? _duration = '24 ساعة';
  final _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The server reads the number + unit; the text also goes to the supervisor. null = until further notice.
    final options = <String?, String>{
      '24 ساعة': tr(context, '24 ساعة', '24 hours'),
      '3 أيام': tr(context, '3 أيام', '3 days'),
      '1 أسبوع': tr(context, 'أسبوع', '1 week'),
      null: tr(context, 'لحين إشعار آخر', 'Until further notice'),
    };
    return OpsSheetBody(
      title: tr(context, 'تعليق ${widget.name}', 'Suspend ${widget.name}'),
      subtitle: tr(context, 'هيتقفل حسابه والسبب يوصله', 'Their account is locked and they get the reason'),
      icon: Icons.pause_circle_outline,
      iconTone: OpsTone.warning,
      children: [
        OpsChips(chips: [
          for (final o in options.entries)
            OpsChipData(o.value, selected: _duration == o.key, onTap: () => setState(() => _duration = o.key)),
        ]),
        OpsField(
          label: tr(context, 'الرسالة للمشرف', 'Message to the supervisor'),
          controller: _message,
          maxLines: 3,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
      ],
      actions: [
        OpsButton(label: tr(context, 'رجوع', 'Back'), kind: OpsButtonKind.outline, onPressed: () => Navigator.of(context).pop()),
        OpsButton(
          label: tr(context, 'تعليق', 'Suspend'),
          kind: OpsButtonKind.dangerSolid,
          onPressed: _message.text.trim().length < 2 ? null : () => Navigator.of(context).pop((_duration, _message.text.trim())),
        ),
      ],
    );
  }
}
