import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_requests_common.dart';

/// Change the action or redirect it (TM_Override.png): the supervisor's
/// action and reason, then accept / confirm / final reject / redirect to
/// another supervisor of the same section, with a note. Pops `true` when the
/// decision is saved. [item] is a row of `requests` or of `decisions`.
class TmOverrideScreen extends StatefulWidget {
  const TmOverrideScreen({super.key, required this.item, this.initialAction});
  final Map<String, dynamic> item;

  /// accept | confirm | reject | redirect, preselected.
  final String? initialAction;

  @override
  State<TmOverrideScreen> createState() => _TmOverrideScreenState();
}

class _TmOverrideScreenState extends State<TmOverrideScreen> {
  late String? _action = widget.initialAction;
  final _note = TextEditingController();
  List<Map<String, dynamic>>? _candidates;
  String? _candidatesError;
  int? _target;
  bool _busy = false;

  Map<String, dynamic> get _item => widget.item;

  @override
  void initState() {
    super.initState();
    if (_action == 'redirect') _loadCandidates();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    if (_candidates != null) return;
    final result = await tmApi.redirectCandidates(kind: _item.tmKind, excludeId: _item.tmSupervisorId);
    if (!mounted) return;
    setState(() => result.fold((f) => _candidatesError = f.message, (list) {
          _candidates = list;
          _candidatesError = null;
        }));
  }

  void _choose(String action) {
    setState(() => _action = action);
    if (action == 'redirect') _loadCandidates();
  }

  bool get _noteRequired => _action == 'reject' || _action == 'redirect';

  bool get _canSubmit =>
      _action != null &&
      !_busy &&
      (!_noteRequired || _note.text.trim().isNotEmpty) &&
      (_action != 'redirect' || _target != null);

  Future<void> _submit() async {
    setState(() => _busy = true);
    final note = _note.text.trim();
    final ok = await tmRun(
      context,
      () => tmApi.override(_item.tmKind, _item.tmItemId,
          action: _action!, targetSupervisorId: _action == 'redirect' ? _target : null, note: note.isEmpty ? null : note),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  String _submitLabel(BuildContext context) {
    final target = _candidates?.where((c) => c.integer('id') == _target).firstOrNull;
    return switch (_action) {
      'accept' => tr(context, 'قبول', 'Accept'),
      'confirm' => tr(context, 'تأكيد قرار المشرف', 'Confirm decision'),
      'reject' => tr(context, 'رفض نهائي', 'Reject for good'),
      'redirect' => target == null
          ? tr(context, 'إعادة التوجيه', 'Redirect')
          : tr(context, 'إعادة التوجيه لـ ${target.str('name').split(' ').first}',
              'Redirect to ${target.str('name').split(' ').first}'),
      _ => tr(context, 'اختار إجراء', 'Pick an action'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final held = _item.tmStatus == 'held';
    final kindName = tmKindLabel(context, _item.tmKind);
    final noun = switch (_item.tmKind) {
      'merchants' => tr(context, 'التاجر', 'merchant'),
      'services' => tr(context, 'الطلب', 'request'),
      'promotions' => tr(context, 'التمويل', 'promotion'),
      'wasalny_providers' => tr(context, 'مقدم الخدمة', 'provider'),
      _ => tr(context, 'المنتج', 'product'),
    };
    final options = [
      ('accept', tr(context, 'قبول $noun', 'Accept the $noun'),
          tr(context, 'يتنشر على طول ويتلغي قرار المشرف', 'Goes live now; the supervisor\'s decision is cancelled')),
      ('confirm', held ? tr(context, 'تأكيد التعليق', 'Confirm the hold') : tr(context, 'تأكيد الرفض', 'Confirm the rejection'),
          tr(context, 'قرار المشرف يفضل زي ما هو ويخرج من قايمتك', 'The supervisor\'s decision stays; leaves your list')),
      ('reject', tr(context, 'رفض نهائي', 'Reject for good'),
          tr(context, 'يترفض ويتبعت السبب لصاحبه', 'Rejected; the reason is sent to the owner')),
      ('redirect', tr(context, 'إعادة توجيه لمشرف تاني', 'Redirect to another supervisor'),
          tr(context, 'يتراجع من جديد عند مشرف تختاره', 'Reviewed again by a supervisor you choose')),
    ];
    final at = _item.date('decidedAt') ?? _item.date('createdAt');
    final owner = _item.str('owner');
    return OpsPage(
      title: tr(context, 'تعديل الإجراء أو إعادة توجيهه', 'Change or redirect the action'),
      subtitle: ['$kindName «${_item.str('title')}»', if (owner.isNotEmpty && owner != _item.str('title')) owner].join(' · '),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          OpsCard(
            color: AppColors.warningLight,
            borderColor: AppColors.warningBorder,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '${tr(context, 'إجراء المشرف', 'Supervisor\'s action')}: ',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                TextSpan(text: [
                  held ? tr(context, 'تعليق', 'Hold') : tr(context, 'رفض', 'Reject'),
                  _item.tmSupervisorName,
                  if (at != null) timeOf(at),
                ].join(' · ')),
              ]), style: TextStyle(color: AppColors.ink)),
              if (_item.tmReason.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text.rich(TextSpan(children: [
                  TextSpan(text: '${tr(context, 'السبب', 'Reason')}: ', style: const TextStyle(fontWeight: FontWeight.w800)),
                  TextSpan(text: _item.tmReason),
                ]), style: TextStyle(color: AppColors.ink)),
              ],
            ]),
          ),
          for (final (key, title, hint) in options)
            OpsCard(
              onTap: () => _choose(key),
              color: AppColors.surface,
              borderColor: _action == key ? AppColors.primaryDark : null,
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
                    Text(hint, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ]),
                ),
                Icon(_action == key ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: _action == key ? AppColors.primaryDark : AppColors.textMuted),
              ]),
            ),
          if (_action == 'redirect') ...[
            OpsSectionTitle(tr(context, 'المشرف', 'Supervisor')),
            if (_candidatesError != null)
              OpsErrorView(message: _candidatesError!, onRetry: () {
                setState(() => _candidatesError = null);
                _loadCandidates();
              })
            else if (_candidates == null)
              const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
            else if (_candidates!.isEmpty)
              OpsNote(
                tr(context, 'مفيش مشرف تاني من نفس القسم متاح', 'No other supervisor of this section is available'),
                tone: OpsTone.warning,
              )
            else
              DropdownButtonFormField<int>(
                initialValue: _target,
                isExpanded: true,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                hint: Text(tr(context, 'اختار المشرف', 'Choose the supervisor')),
                items: [
                  for (final c in _candidates!)
                    DropdownMenuItem(
                      value: c.integer('id'),
                      child: Text(
                        [
                          c.str('name'),
                          tmTypeLabel(context, c.str('type')),
                          c.flag('online') ? tr(context, 'متصل', 'Online') : tr(context, 'مش متصل', 'Offline'),
                          tr(context, '${c.integer('todayActions')} إجراء النهارده', '${c.integer('todayActions')} today'),
                        ].join(' · '),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _target = v),
              ),
            const SizedBox(height: 12),
          ],
          OpsField(
            label: _noteRequired
                ? (_action == 'reject' ? tr(context, 'سبب الرفض', 'Rejection reason') : tr(context, 'توجيهك للمشرف', 'Your note to the supervisor'))
                : tr(context, 'ملاحظة للمشرفين (اختياري)', 'Note to supervisors (optional)'),
            controller: _note,
            maxLines: 3,
            required: _noteRequired,
            onChanged: (_) => setState(() {}),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              tr(context, '${_item.tmSupervisorName} هيوصله إشعار بالتعديل، والقرار بيتسجّل في سجلك وسجله.',
                  '${_item.tmSupervisorName} is notified; the decision is saved in your log and theirs.'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          OpsButtonRow(flex: const [1, 2], children: [
            OpsButton(
              label: tr(context, 'رجوع', 'Back'),
              kind: OpsButtonKind.outline,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            OpsButton(
              label: _submitLabel(context),
              kind: _action == 'reject' ? OpsButtonKind.dangerSolid : OpsButtonKind.primary,
              busy: _busy,
              onPressed: _canSubmit ? _submit : null,
            ),
          ]),
        ],
      ),
    );
  }
}
