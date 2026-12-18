import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/unassigned_reviews/data/unassigned_reviews_api.dart';
import 'package:barwah_app/features/unassigned_reviews/presentation/widgets/unassigned_review_common.dart';

enum UnassignedReviewAction { assign, decide }

/// One item of «إعلانات بدون مشرف»: assign its review to a supervisor of the
/// same section (any governorate, same one first), or (when there is none) accept /
/// reject / hold it yourself. Pops `true` when saved.
class UnassignedReviewActionScreen extends StatefulWidget {
  const UnassignedReviewActionScreen({super.key, required this.item, required this.action});

  final UrJson item;
  final UnassignedReviewAction action;

  @override
  State<UnassignedReviewActionScreen> createState() => _UnassignedReviewActionScreenState();
}

class _UnassignedReviewActionScreenState extends State<UnassignedReviewActionScreen> {
  final _note = TextEditingController();
  List<UrJson>? _candidates;
  String? _candidatesError;
  int? _target;

  /// accept | reject | hold (decide mode).
  String? _decision;
  bool _busy = false;

  UrJson get _item => widget.item;
  bool get _assigning => widget.action == UnassignedReviewAction.assign;

  @override
  void initState() {
    super.initState();
    if (_assigning) _loadCandidates();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    final result = await urApi.candidates(_item.integer('id'));
    if (!mounted) return;
    setState(() => result.fold((f) => _candidatesError = f.message, (list) {
          _candidates = list;
          _candidatesError = null;
        }));
  }

  bool get _noteRequired => !_assigning && (_decision == 'reject' || _decision == 'hold');

  bool get _canSubmit {
    if (_busy) return false;
    if (_assigning) return _target != null;
    return _decision != null && (!_noteRequired || _note.text.trim().length >= 3);
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final id = _item.integer('id');
    final note = _note.text.trim();
    final ok = await urRun(
      context,
      () => _assigning
          ? urApi.assign(id, supervisorId: _target!, note: note.isEmpty ? null : note)
          : urApi.decide(id, action: _decision!, note: note.isEmpty ? null : note),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  String _cityNames(UrJson c) {
    final ar = isArabic(context);
    // النطاق كله (كل محافظات المشرف) زي ما السيرفر بيبعته.
    if (c.str('areasText').isNotEmpty) return c.str('areasText');
    final names = c
        .objs('cities')
        .map((x) => ar || x.str('nameEn').isEmpty ? x.str('name') : x.str('nameEn'))
        .where((s) => s.isNotEmpty)
        .toList();
    final gov = ar || c.str('governorateEn').isEmpty ? c.str('governorate') : c.str('governorateEn');
    final where = names.isEmpty ? tr(context, 'كل المدن', 'All cities') : names.join('، ');
    return gov.isEmpty ? where : '$where · $gov';
  }

  List<Widget> _assignSection(BuildContext context) {
    if (_candidatesError != null) {
      return [
        OpsErrorView(message: _candidatesError!, onRetry: () {
          setState(() => _candidatesError = null);
          _loadCandidates();
        }),
      ];
    }
    if (_candidates == null) {
      return const [Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))];
    }
    if (_candidates!.isEmpty) {
      return [
        OpsNote(
          tr(context, 'مفيش ولا مشرف شغال من نفس القسم. راجعه بنفسك من «مراجعة بنفسي».',
              'No active supervisor of this section. Review it yourself instead.'),
          tone: OpsTone.warning,
        ),
      ];
    }
    return [
      OpsSectionTitle(tr(context, 'المشرف', 'Supervisor')),
      for (final c in _candidates!)
        OpsCard(
          onTap: c.flag('current') ? null : () => setState(() => _target = c.integer('id')),
          color: AppColors.surface,
          borderColor: _target == c.integer('id') ? AppColors.primaryDark : null,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.str('name'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
                Text(
                  [
                    _cityNames(c),
                    tr(context, '${c.integer('assignedNow')} متسند له دلوقتي', '${c.integer('assignedNow')} assigned now'),
                    if (c.flag('current')) tr(context, 'متسند له العنصر ده', 'Has this item'),
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ]),
            ),
            Icon(_target == c.integer('id') ? Icons.radio_button_checked : Icons.radio_button_off,
                color: _target == c.integer('id') ? AppColors.primaryDark : AppColors.textMuted),
          ]),
        ),
    ];
  }

  List<Widget> _decideSection(BuildContext context) {
    final options = [
      ('accept', tr(context, 'قبول', 'Accept'), tr(context, 'يتنشر ويتبلّغ صاحبه', 'Goes live; the owner is notified')),
      ('hold', tr(context, 'تعليق', 'Hold'), tr(context, 'يتعلّق ويتبعت السبب لصاحبه', 'Put on hold; the reason goes to the owner')),
      ('reject', tr(context, 'رفض', 'Reject'), tr(context, 'يترفض ويتبعت السبب لصاحبه', 'Rejected; the reason goes to the owner')),
    ];
    return [
      OpsNote(
        tr(context, 'مفيش ولا مشرف شغال من نفس القسم، فإنت اللي بتراجع العنصر ده.',
            'There is no active supervisor of this section, so you review this item.'),
        tone: OpsTone.warning,
      ),
      for (final (key, title, hint) in options)
        OpsCard(
          onTap: () => setState(() => _decision = key),
          color: AppColors.surface,
          borderColor: _decision == key ? AppColors.primaryDark : null,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
                Text(hint, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ]),
            ),
            Icon(_decision == key ? Icons.radio_button_checked : Icons.radio_button_off,
                color: _decision == key ? AppColors.primaryDark : AppColors.textMuted),
          ]),
        ),
    ];
  }

  String _submitLabel(BuildContext context) {
    if (_assigning) {
      final target = _candidates?.where((c) => c.integer('id') == _target).firstOrNull;
      return target == null
          ? tr(context, 'اختار مشرف', 'Choose a supervisor')
          : tr(context, 'إسناد لـ ${target.str('name').split(' ').first}', 'Assign to ${target.str('name').split(' ').first}');
    }
    return switch (_decision) {
      'accept' => tr(context, 'قبول', 'Accept'),
      'hold' => tr(context, 'تعليق', 'Hold'),
      'reject' => tr(context, 'رفض', 'Reject'),
      _ => tr(context, 'اختار قرار', 'Pick a decision'),
    };
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: _assigning ? tr(context, 'إسناد المراجعة', 'Assign the review') : tr(context, 'مراجعة بنفسي', 'Review myself'),
      subtitle: '${urKindLabel(context, _item.str('kind'))} «${_item.str('title')}» · ${urPlaceLabel(context, _item.obj('place'))}',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          ...(_assigning ? _assignSection(context) : _decideSection(context)),
          const SizedBox(height: 4),
          OpsField(
            label: _noteRequired
                ? (_decision == 'reject' ? tr(context, 'سبب الرفض', 'Rejection reason') : tr(context, 'سبب التعليق', 'Hold reason'))
                : tr(context, 'ملاحظة (اختياري)', 'Note (optional)'),
            controller: _note,
            maxLines: 3,
            required: _noteRequired,
            onChanged: (_) => setState(() {}),
          ),
          if (_assigning)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                tr(context, 'المشرف هيوصله إشعار والعنصر هيظهر في قايمته لحد ما يتوفر مشرف للمنطقة.',
                    'The supervisor is notified and the item shows in their queue until the area has a supervisor.'),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          const SizedBox(height: 8),
          OpsButtonRow(flex: const [1, 2], children: [
            OpsButton(
              label: tr(context, 'رجوع', 'Back'),
              kind: OpsButtonKind.outline,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            OpsButton(
              label: _submitLabel(context),
              kind: _decision == 'reject' ? OpsButtonKind.dangerSolid : OpsButtonKind.primary,
              busy: _busy,
              onPressed: _canSubmit ? _submit : null,
            ),
          ]),
        ],
      ),
    );
  }
}
