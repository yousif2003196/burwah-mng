import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// تصعيد طلب كاش أو مراجعة طلب مندوب: مشرف المناديب ← مدير الحركة بتاعه ← المدير التنفيذي.

/// شارة على الكارت: الطلب متصعّد وعند مين دلوقتي. null = مش متصعّد.
Widget? escalationBadge(BuildContext context, Map<String, dynamic> row) {
  final e = row.objOrNull('escalation');
  if (e == null) return null;
  return OpsBadge(tr(context, 'متصعّد · ${e.str('stageLabel')}', 'Escalated · ${e.str('stage')}'),
      icon: Icons.trending_up, tone: OpsTone.warning);
}

/// ملاحظة في التفاصيل: مين صعّده وليه، وعند مين دلوقتي.
class EscalationNote extends StatelessWidget {
  const EscalationNote({super.key, required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final e = row.objOrNull('escalation');
    if (e == null) return const SizedBox.shrink();
    return OpsNote(
      tr(context, 'متصعّد من ${e.str('supervisorName', '—')} · ${e.str('stageLabel')} · ${ago(context, e.date('createdAt'))}\nالسبب: ${e.str('reason')}',
          'Escalated by ${e.str('supervisorName', '—')} · ${ago(context, e.date('createdAt'))}\nReason: ${e.str('reason')}'),
      tone: OpsTone.warning,
    );
  }
}

/// عدّاد: فاضل قد إيه وطلب الكاش يتصعّد لوحده لو محدش قرر (`autoEscalateAt` من السيرفر).
class AutoEscalateCountdown extends StatefulWidget {
  const AutoEscalateCountdown({super.key, required this.at});

  final DateTime at;

  @override
  State<AutoEscalateCountdown> createState() => _AutoEscalateCountdownState();
}

class _AutoEscalateCountdownState extends State<AutoEscalateCountdown> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = (widget.at.difference(DateTime.now()).inSeconds / 60).ceil();
    return OpsBadge(
      minutes <= 0
          ? tr(context, 'المهلة خلصت، بيتصعّد دلوقتي', 'Time is up, escalating now')
          : tr(context, 'هيتصعّد لوحده بعد $minutes د', 'Auto-escalates in ${minutes}m'),
      icon: Icons.timer_outlined,
      tone: minutes <= 15 ? OpsTone.danger : OpsTone.warning,
    );
  }
}

/// بيسأل عن سبب التصعيد (إجباري). null = اتلغى.
Future<String?> askEscalationReason(BuildContext context, {required int orderId}) =>
    showOpsSheet<String>(context, (_) => _EscalateSheet(orderId: orderId));

class _EscalateSheet extends StatefulWidget {
  const _EscalateSheet({required this.orderId});

  final int orderId;

  @override
  State<_EscalateSheet> createState() => _EscalateSheetState();
}

class _EscalateSheetState extends State<_EscalateSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _reason.text.trim();
    return OpsSheetBody(
      title: tr(context, 'تصعيد الطلب #${widget.orderId}', 'Escalate order #${widget.orderId}'),
      subtitle: tr(context, 'القرار هيبقى عند مديرك، وهيوصلك إشعار باللي اتقرر', 'Your manager decides and you are notified'),
      icon: Icons.trending_up,
      iconTone: OpsTone.warning,
      children: [
        OpsField(
          label: tr(context, 'سبب التصعيد', 'Reason'),
          controller: _reason,
          hint: tr(context, 'إيه اللي معطّلك في الطلب ده؟', 'What is blocking you?'),
          maxLines: 4,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'صعّد', 'Escalate'),
          icon: Icons.trending_up,
          kind: OpsButtonKind.warning,
          onPressed: text.length < 5 ? null : () => Navigator.pop(context, text),
        ),
        OpsButton(label: tr(context, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}
