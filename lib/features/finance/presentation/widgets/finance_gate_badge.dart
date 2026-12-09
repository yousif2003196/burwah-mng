import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_gate_screen.dart';

/// شارة حالة طلب بوابة القرارات المالية على البند نفسه:
/// «مستني الأدمن» (و«في نقاش»)، «الأدمن وافق – نفّذ» (الضغط بيفتح الطلب يتنفذ)، أو «الأدمن رفض».
/// [lookup] بيدوّر في [FinanceGateRefs]، والشارة بتتحدث لوحدها لما الكاش يتحدث.
class FinanceGateBadge extends StatelessWidget {
  const FinanceGateBadge({super.key, required this.lookup, this.onChanged});

  final FinanceGateRef? Function() lookup;

  /// بعد ما الطلب يتفتح ويتقفل (يمكن اتنفذ): الشاشة تحمّل تاني.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: FinanceGateRefs.changes,
        builder: (context, _, __) {
          final ref = lookup();
          if (ref == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: FinanceGateChip(gate: ref, onChanged: onChanged),
          );
        },
      );
}

/// الشارة نفسها لطلب معروف.
class FinanceGateChip extends StatelessWidget {
  const FinanceGateChip({super.key, required this.gate, this.onChanged});

  final FinanceGateRef gate;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final (text, tone, icon) = _look(context, gate);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => openFinanceGateRequest(context, gate.id, onChanged: onChanged),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        OpsBadge(text, tone: tone, icon: icon),
        if (gate.discussing) ...[
          const SizedBox(width: 4),
          OpsBadge(tr(context, 'في نقاش', 'Discussing'), tone: OpsTone.warning, icon: Icons.forum_outlined),
        ],
      ]),
    );
  }

  static (String, OpsTone, IconData) _look(BuildContext context, FinanceGateRef g) {
    if (g.fromFinance) {
      if (g.approved) return (tr(context, 'الأدمن وافق – نفّذ', 'Admin approved – run it'), OpsTone.success, Icons.play_circle_outline);
      if (g.rejected) return (tr(context, 'الأدمن رفض', 'Admin rejected'), OpsTone.danger, Icons.block);
      return (tr(context, 'مستني الأدمن', 'Waiting for admin'), OpsTone.info, Icons.hourglass_top);
    }
    if (g.approved) return (tr(context, 'اتوافق – مستني التنفيذ', 'Approved – not applied yet'), OpsTone.success, Icons.play_circle_outline);
    if (g.rejected) return (tr(context, 'اترفض', 'Rejected'), OpsTone.danger, Icons.block);
    return (tr(context, 'مستني المشرف المالي', 'Waiting for finance'), OpsTone.info, Icons.hourglass_top);
  }
}

/// بانر لشاشات الإعدادات والنسب: «فيه تعديل مستني الأدمن» لكل طلب مفتوح على [paths]، والضغط بيفتحه.
class FinanceGatePendingBanner extends StatelessWidget {
  const FinanceGatePendingBanner({super.key, required this.paths, this.onChanged});

  final List<String> paths;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: FinanceGateRefs.changes,
        builder: (context, _, __) {
          final open = FinanceGateRefs.openOn(paths);
          if (open.isEmpty) return const SizedBox.shrink();
          return Column(children: [for (final g in open) _row(context, g)]);
        },
      );

  Widget _row(BuildContext context, FinanceGateRef g) {
    final approved = g.approved;
    final headline = g.fromFinance
        ? (approved
            ? tr(context, 'الأدمن وافق على تعديل ولسه ما اتنفذش', 'The admin approved a change: run it')
            : tr(context, 'فيه تعديل مستني الأدمن', 'A change is waiting for the admin'))
        : (approved
            ? tr(context, 'تعديل من الأدمن اتوافق ولسه ما اتطبقش', 'An admin change is approved but not applied')
            : tr(context, 'فيه تعديل من الأدمن مستني المشرف المالي', 'An admin change is waiting for finance'));
    return OpsCard(
      padding: const EdgeInsets.all(12),
      borderColor: approved ? AppColors.successBorder : AppColors.info,
      onTap: () => openFinanceGateRequest(context, g.id, onChanged: onChanged),
      child: Row(children: [
        Icon(approved ? Icons.play_circle_outline : Icons.hourglass_top, color: approved ? AppColors.successDark : AppColors.info),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(headline, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            Text('${g.title} · ${g.statusLabel}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ]),
        ),
        Icon(Icons.chevron_left, color: AppColors.textMuted),
      ]),
    );
  }
}

/// بيفتح تفاصيل الطلب (شات، تنفيذ، إلغاء)، وبعد ما يتقفل بيحدّث الكاش و[onChanged].
Future<void> openFinanceGateRequest(BuildContext context, int id, {VoidCallback? onChanged}) async {
  await pushPage<void>(context, FinanceGateDetailScreen(id: id));
  await FinanceGateRefs.refresh();
  onChanged?.call();
}

/// أزرار القرار على بند عليه طلب في بوابة القرارات المالية:
/// - مستني الأدمن (أو في نقاش): ملاحظة إن القرار لسه ما اتنفذش، ومن غير أزرار (عشان ميتبعتش قرار تاني).
/// - الأدمن وافق: زرار «نفّذ» بيفتح الطلب يتنفذ.
/// - مفيش طلب (أو اترفض): [child] (الأزرار العادية).
class FinanceGateItemActions extends StatelessWidget {
  const FinanceGateItemActions({super.key, required this.gate, required this.child, this.onChanged});

  final FinanceGateRef? gate;
  final Widget child;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final g = gate;
    if (g == null || g.rejected) return child;
    if (g.approved) {
      return OpsButton(
        label: g.fromFinance ? tr(context, 'الأدمن وافق – نفّذ', 'Admin approved – run it') : tr(context, 'اتوافق – نفّذ', 'Approved – run it'),
        icon: Icons.play_circle_outline,
        onPressed: () => openFinanceGateRequest(context, g.id, onChanged: onChanged),
      );
    }
    return OpsNote(
      g.fromFinance
          ? tr(context, '«${g.title}» مستني موافقة الأدمن، ولسه ما اتنفذش. تابعه أو الغيه من الشارة.',
              '«${g.title}» is waiting for the admin and has not run yet.')
          : tr(context, '«${g.title}» مستني المشرف المالي.', '«${g.title}» is waiting for finance.'),
      margin: EdgeInsets.zero,
    );
  }
}
