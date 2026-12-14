import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// Hold / final reject sheet (Decision.png). Returns true when the decision
/// was saved. The reason reaches the courier as a notification and goes to
/// the decision log on the server.
///
/// [completeData]: «طلب استكمال البيانات»: a hold that only asks the courier
/// to upload the missing / unclear documents (no reject option).
Future<bool?> showApplicationDecisionSheet(
  BuildContext context, {
  required CourierApplication item,
  required bool reject,
  bool completeData = false,
}) =>
    showOpsSheet<bool>(context, (_) => _DecisionSheet(item: item, reject: reject && !completeData, completeData: completeData));

class _DecisionSheet extends StatefulWidget {
  const _DecisionSheet({required this.item, required this.reject, this.completeData = false});
  final CourierApplication item;
  final bool reject;
  final bool completeData;

  @override
  State<_DecisionSheet> createState() => _DecisionSheetState();
}

class _DecisionSheetState extends State<_DecisionSheet> {
  late bool _reject = widget.reject;
  final _reasons = <String>{};
  late final _docs = <String>{...widget.item.missingDocs};
  final _message = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  List<String> _quickReasons(BuildContext context) => [
        tr(context, 'صورة مستند مش واضحة', 'A document photo is unclear'),
        tr(context, 'مستند ناقص', 'A document is missing'),
        tr(context, 'مستند منتهي', 'A document has expired'),
        tr(context, 'البيانات مش مطابقة للبطاقة', 'Details do not match the ID'),
        tr(context, 'السن أقل من المسموح', 'Under the allowed age'),
        tr(context, 'المنطقة مش متغطية حاليًا', 'Area not covered now'),
      ];

  Future<void> _submit() async {
    setState(() => _busy = true);
    final ok = await perform(
      context,
      csRepo.decide(widget.item.id,
          reject: _reject,
          reasons: _reasons.toList(),
          docsToReupload: _reject ? const [] : _docs.toList(),
          message: _message.text.trim(),
          complete: widget.completeData),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final complete = widget.completeData;
    final valid = complete
        ? _docs.isNotEmpty || _reasons.isNotEmpty || _message.text.trim().length >= 3
        : _reasons.isNotEmpty || _message.text.trim().length >= 3;
    return OpsSheetBody(
      title: complete
          ? tr(context, 'طلب استكمال بيانات ${widget.item.name}', 'Ask ${widget.item.name} to complete data')
          : tr(context, 'قرار على طلب ${widget.item.name}', 'Decision on ${widget.item.name}'),
      subtitle: '#${widget.item.code}',
      icon: complete ? Icons.assignment_late_outlined : _reject ? Icons.block : Icons.pause_circle_outline,
      iconTone: complete ? OpsTone.info : _reject ? OpsTone.danger : OpsTone.warning,
      children: [
        if (!complete) ...[
          OpsSegmented(
            labels: [tr(context, 'تعليق', 'Hold'), tr(context, 'رفض نهائي', 'Final reject')],
            index: _reject ? 1 : 0,
            onChanged: (i) => setState(() => _reject = i == 1),
          ),
          const SizedBox(height: 14),
        ],
        OpsLabel(tr(context, 'أسباب سريعة', 'Quick reasons'), required: !complete),
        OpsChoiceWrap(
          options: _quickReasons(context),
          isSelected: _reasons.contains,
          onTap: (r) => setState(() => _reasons.contains(r) ? _reasons.remove(r) : _reasons.add(r)),
        ),
        if (!_reject) ...[
          OpsLabel(complete
              ? tr(context, 'المستندات المطلوب يرفعها أو يعيد رفعها', 'Documents to upload or re-upload')
              : tr(context, 'المستند المطلوب يعيد رفعه', 'Documents to re-upload')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in courierDocKeys)
              OpsPill(
                label: docKeyLabel(context, k),
                selected: _docs.contains(k),
                onTap: () => setState(() => _docs.contains(k) ? _docs.remove(k) : _docs.add(k)),
              ),
          ]),
          const SizedBox(height: 14),
        ],
        OpsField(
          label: tr(context, 'رسالة للمندوب', 'Message to the courier'),
          controller: _message,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
        ),
        OpsNote(complete
            ? tr(context, 'المندوب هيوصله إشعار بالمطلوب، والطلب يفضل معلّق لحد ما يرفع البيانات وترجّعه للمراجعة.',
                'The courier is notified of what is missing; the request stays on hold until they upload it.')
            : tr(context, 'السبب هيوصل للمندوب كإشعار ويتسجّل في سجل القرارات.',
                'The reason is sent to the courier and saved in the decision log.')),
      ],
      actions: [
        OpsButton(
          label: complete
              ? tr(context, 'ابعت طلب الاستكمال', 'Send request')
              : _reject ? tr(context, 'رفض نهائي', 'Reject') : tr(context, 'تعليق الطلب', 'Hold request'),
          kind: complete ? OpsButtonKind.primary : _reject ? OpsButtonKind.dangerSolid : OpsButtonKind.warning,
          busy: _busy,
          onPressed: valid && !_busy ? _submit : null,
        ),
      ],
    );
  }
}
