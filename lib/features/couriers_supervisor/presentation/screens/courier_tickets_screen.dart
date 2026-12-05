import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';

/// Courier support tickets (Tickets.png): new / following / escalated /
/// resolved, with reply, escalate (to the traffic manager) and resolve.
/// [onNewCount] feeds the tab badge.
class CourierTicketsScreen extends StatefulWidget {
  const CourierTicketsScreen({super.key, this.onNewCount});
  final ValueChanged<int>? onNewCount;

  @override
  State<CourierTicketsScreen> createState() => _CourierTicketsScreenState();
}

class _CourierTicketsScreenState extends State<CourierTicketsScreen> {
  String _status = 'new';
  late final _cubit = RemoteCubit<TicketsPage>(() => csRepo.tickets(_status))..load();

  @override
  void initState() {
    super.initState();
    _cubit.stream.listen((s) {
      if (s is RemoteLoaded<TicketsPage>) widget.onNewCount?.call(s.data.counts['new'] ?? 0);
    });
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set(String s) {
    setState(() => _status = s);
    _cubit.reloadWith(() => csRepo.tickets(s));
  }

  @override
  Widget build(BuildContext context) {
    final labels = {
      'new': tr(context, 'جديدة', 'New'),
      'following': tr(context, 'بتتابعها', 'Following'),
      'escalated': tr(context, 'مصعّدة', 'Escalated'),
      'resolved': tr(context, 'اتحلّت', 'Resolved'),
    };
    return OpsRemoteList<TicketsPage>(
      cubit: _cubit,
      builder: (context, page) => [
        OpsChips(chips: [
          for (final e in labels.entries)
            OpsChipData(e.value, selected: _status == e.key, count: page.counts[e.key], onTap: () => _set(e.key)),
        ]),
        if (page.items.isEmpty)
          OpsEmpty(icon: Icons.support_agent_outlined, text: tr(context, 'مفيش تذاكر هنا', 'No tickets here'))
        else
          for (final t in page.items) _TicketCard(ticket: t, onChanged: _cubit.load),
      ],
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.onChanged});
  final CourierTicket ticket;
  final VoidCallback onChanged;

  Future<void> _text(BuildContext context, {required String title, required String button, required bool escalate, required bool resolve}) async {
    final controller = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => OpsSheetBody(
          title: title,
          subtitle: '#${ticket.code} · ${ticket.courierName}',
          icon: escalate ? Icons.trending_up : (resolve ? Icons.check_circle_outline : Icons.reply),
          iconTone: escalate ? OpsTone.warning : (resolve ? OpsTone.success : OpsTone.info),
          children: [
            OpsField(label: tr(context, 'الرسالة', 'Message'), controller: controller, maxLines: 4, required: true, onChanged: (_) => setSheet(() {})),
            if (escalate)
              OpsNote(tr(context, 'التذكرة هتروح لمدير الحركة.', 'The ticket goes to the traffic manager.'), tone: OpsTone.warning),
          ],
          actions: [
            OpsButton(
              label: button,
              onPressed: controller.text.trim().length < 2
                  ? null
                  : () async {
                      final msg = controller.text.trim();
                      final call = escalate
                          ? csRepo.escalateTicket(ticket.id, msg)
                          : resolve
                              ? csRepo.resolveTicket(ticket.id, msg)
                              : csRepo.replyTicket(ticket.id, msg);
                      if (await perform(sheet, call) && sheet.mounted) Navigator.of(sheet).pop(true);
                    },
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (ok == true) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final (priorityLabel, priorityTone) = switch (t.priority) {
      'urgent' => (tr(context, 'عاجلة', 'Urgent'), OpsTone.danger),
      'high' => (tr(context, 'مهمة', 'High'), OpsTone.warning),
      _ => (tr(context, 'عادية', 'Normal'), OpsTone.neutral),
    };
    final open = t.state != 'resolved';
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(priorityLabel, tone: priorityTone),
          const SizedBox(width: 6),
          if (t.orderId != null) OpsBadge(tr(context, 'طلب #${t.orderId}', 'Order #${t.orderId}')),
          const Spacer(),
          Text('#${t.code}', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ]),
        const SizedBox(height: 8),
        Text(t.title, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
        if (t.description.isNotEmpty)
          Text(t.description, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        const SizedBox(height: 6),
        InkWell(
          onTap: t.courierId == null ? null : () => openDirectChat(context, userId: t.courierId!, title: t.courierName, subtitle: '#${t.code}'),
          child: Text(
            [t.courierName, t.courierPhone, ago(context, t.createdAt)].where((s) => s.isNotEmpty).join(' · '),
            style: TextStyle(fontSize: 12, color: AppColors.primaryDark),
          ),
        ),
        if (t.resolution.isNotEmpty) ...[
          const SizedBox(height: 6),
          OpsNote(t.resolution, tone: open ? OpsTone.info : OpsTone.success, margin: EdgeInsets.zero),
        ],
        if (open) ...[
          const SizedBox(height: 10),
          OpsButtonRow(children: [
            OpsButton(
              label: tr(context, 'رد', 'Reply'),
              kind: OpsButtonKind.tonal,
              onPressed: () => _text(context, title: tr(context, 'رد على المندوب', 'Reply to courier'), button: tr(context, 'إرسال', 'Send'), escalate: false, resolve: false),
            ),
            if (t.state != 'escalated' && context.can(Permission.escalate))
              OpsButton(
                label: tr(context, 'تصعيد', 'Escalate'),
                kind: OpsButtonKind.warning,
                onPressed: () => _text(context, title: tr(context, 'تصعيد لمدير الحركة', 'Escalate to traffic manager'), button: tr(context, 'تصعيد', 'Escalate'), escalate: true, resolve: false),
              ),
            OpsButton(
              label: tr(context, 'حل التذكرة', 'Resolve'),
              onPressed: () => _text(context, title: tr(context, 'حل التذكرة', 'Resolve ticket'), button: tr(context, 'تم الحل', 'Resolve'), escalate: false, resolve: true),
            ),
          ]),
        ],
      ]),
    );
  }
}
