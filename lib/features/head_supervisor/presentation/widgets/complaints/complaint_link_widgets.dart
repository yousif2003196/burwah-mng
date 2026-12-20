import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/merchant_complaint.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/boss_formatters.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/complaints/complaint_common.dart';

/// Badge for what the complaint is about: a service / an order / an ad.
class ComplaintLinkChip extends StatelessWidget {
  final String linkType;
  final bool escalated;
  const ComplaintLinkChip({super.key, required this.linkType, this.escalated = false});

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String ar, String en, Color color, Color bg) = switch (linkType) {
      'service' => (Icons.home_repair_service_outlined, 'على خدمة', 'Service', AppColors.infoDark, AppColors.infoLight),
      'order' => (Icons.inventory_2_outlined, 'على أوردر', 'Order', AppColors.warningDark, AppColors.warningLight),
      'ad' => (Icons.campaign_outlined, 'على إعلان', 'Ad', AppColors.successDark, AppColors.successLight),
      'auction' => (Icons.gavel_outlined, 'على مزاد', 'Auction', AppColors.infoDark, AppColors.infoLight),
      _ => (Icons.forum_outlined, 'عامة', 'General', AppColors.textSecondary, AppColors.surfaceLight),
    };
    Widget chip(IconData i, String text, Color c, Color b) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: b, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            MotionIcon(i, size: 13, color: c),
            const SizedBox(width: 4),
            Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c)),
          ]),
        );
    return Wrap(spacing: 6, runSpacing: 4, children: [
      chip(icon, headSupervisorText(context, arabic: ar, english: en), color, bg),
      if (escalated)
        chip(Icons.trending_up, headSupervisorText(context, arabic: 'مصعّدة من مشرف', english: 'Escalated'),
            AppColors.dangerDark, AppColors.dangerLight),
    ]);
  }
}

/// Card for what the complaint is about (the service request or the order).
class ComplaintLinkPanel extends StatelessWidget {
  final ComplaintLink link;
  const ComplaintLinkPanel({super.key, required this.link});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < link.fields.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 8));
      rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _Field(link.fields[i])),
        const SizedBox(width: 8),
        Expanded(child: i + 1 < link.fields.length ? _Field(link.fields[i + 1]) : const SizedBox.shrink()),
      ]));
    }
    return ComplaintWhitePanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _PanelTitle(
          icon: link.type == 'order' ? Icons.inventory_2_outlined : Icons.description_outlined,
          title: link.title,
        ),
        if (link.payment != null) ...[
          ComplaintPaymentBanner(payment: link.payment!),
          const SizedBox(height: 10),
        ],
        if (link.items.isNotEmpty) ...[
          for (final item in link.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Expanded(
                  child: Text('${item.quantity}× ${item.name}',
                      style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
                ),
                Text('${item.price.toStringAsFixed(item.price.truncateToDouble() == item.price ? 0 : 2)} ج.م',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ]),
            ),
          const SizedBox(height: 6),
        ],
        ...rows,
        if (link.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(headSupervisorText(context, arabic: 'الوصف', english: 'Description'),
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Text(link.description, style: TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.ink)),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// How the order was paid and who holds the money: decides which fixes the
/// complaint can get (no wallet refund for money paid outside the platform).
class ComplaintPaymentBanner extends StatelessWidget {
  final ComplaintPayment payment;
  const ComplaintPaymentBanner({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    final outside = payment.paidOutside;
    final color = outside ? AppColors.warningDark : AppColors.successDark;
    final background = outside ? AppColors.warningLight : AppColors.successLight;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MotionIcon(outside ? Icons.handshake_outlined : Icons.account_balance_wallet_outlined, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              headSupervisorText(context, arabic: 'طريقة الدفع: ${payment.label}', english: 'Payment: ${payment.label}'),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: color),
            ),
            if (payment.note.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(payment.note, style: TextStyle(fontSize: 11.5, height: 1.5, color: AppColors.ink)),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Field extends StatelessWidget {
  final (String, String) field;
  const _Field(this.field);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(field.$1, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(field.$2, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
        ]),
      );
}

class _PanelTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  const _PanelTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          MotionIcon(icon, size: 18, color: AppColors.infoDark),
          const SizedBox(width: 6),
          Expanded(
            child: Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
          ),
        ]),
      );
}

/// The supervisor responsible for the complaint subject and their latest
/// decision.
class ComplaintResponsiblePanel extends StatelessWidget {
  final ComplaintAccusedSupervisor supervisor;
  const ComplaintResponsiblePanel({super.key, required this.supervisor});

  @override
  Widget build(BuildContext context) {
    final words = supervisor.name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final initials = words.isEmpty
        ? '؟'
        : words.length == 1
            ? words.first.characters.first
            : '${words.first.characters.first}${words.last.characters.first}';
    return ComplaintWhitePanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _PanelTitle(
          icon: Icons.manage_accounts_outlined,
          title: headSupervisorText(context, arabic: 'المشرف المسؤول', english: 'Responsible supervisor'),
        ),
        if (!supervisor.known)
          Text(
              headSupervisorText(context,
                  arabic: 'مفيش مشرف أخد قرار على محل الشكوى دي.',
                  english: 'No supervisor made a decision on this.'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
        else
          Row(children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: AppColors.successDark,
              child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(supervisor.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.ink)),
                if (supervisor.lastDecision.isNotEmpty)
                  Text(
                      headSupervisorText(context,
                          arabic: 'آخر قرار: ${supervisor.lastDecision}',
                          english: 'Last decision: ${supervisor.lastDecision}'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, height: 1.5, color: AppColors.textSecondary)),
                if (supervisor.lastDecisionAt != null)
                  Text(bossElapsed(context, supervisor.lastDecisionAt),
                      style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              ]),
            ),
          ]),
      ]),
    );
  }
}

/// The complaint log (one line per action with its date).
class ComplaintHistoryPanel extends StatelessWidget {
  final String history;
  const ComplaintHistoryPanel({super.key, required this.history});

  @override
  Widget build(BuildContext context) {
    final lines = history.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    return ComplaintWhitePanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _PanelTitle(
          icon: Icons.history,
          title: headSupervisorText(context, arabic: 'سجل الشكوى', english: 'Complaint history'),
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(width: 6, height: 6, decoration: BoxDecoration(color: AppColors.infoDark, shape: BoxShape.circle)),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(line, style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.textSecondary))),
            ]),
          ),
      ]),
    );
  }
}

/// An action button styled like the complaint details buttons, with a text
/// color (danger / warning).
class ComplaintToneButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;
  const ComplaintToneButton({super.key, required this.title, required this.icon, required this.color, required this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: MotionIcon(icon, size: 17, color: color),
          label: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: AppColors.cardBorder),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );
}
