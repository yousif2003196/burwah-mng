import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_day_close_screen.dart';

/// المشرف المالي ميقدرش يسجّل خروج غير لما يقفل يومه ويطابقه مع حساب التطبيق
/// (`GET api/FinanceControls/logout-check`). الأدمن السيرفر بيسمحله دايمًا.
///
/// لو اليوم مش مقفول: بيعرض sheet فيه زرار يفتح «قفل اليوم» على يوم النهارده، وبعد ما يرجع
/// بيتأكد تاني ويخرج لو اتقفل.
Future<void> financeGuardedLogout(BuildContext context, VoidCallback onLogout) async {
  final api = FinanceControlsApi();
  while (context.mounted) {
    final r = await OpsApi.guard(api.logoutCheck);
    if (!context.mounted) return;
    final failure = r.fold((f) => f.message, (_) => null);
    if (failure != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(tr(context, 'تعذر التأكد من قفل اليوم: $failure', 'Could not check the day close: $failure')),
      ));
      return;
    }
    final d = r.getOrElse(() => const {});
    if (d.flag('canLogout')) {
      onLogout();
      return;
    }
    final today = d.str('today');
    final older = d.strs('openDays');
    final go = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'اقفل يومك الأول', 'Close your day first'),
        subtitle: tr(sheet, 'مينفعش تسجّل خروج قبل قفل اليوم', "You can't log out before closing the day"),
        icon: Icons.lock_clock_outlined,
        iconTone: OpsTone.warning,
        children: [
          OpsNote(d.str('message').isNotEmpty
              ? d.str('message')
              : tr(sheet, 'لازم تقفل يوم النهارده وتطابق رصيد البنك مع حساب التطبيق قبل ما تخرج.',
                  "Close today and match the bank balance with the app's account before logging out.")),
          if (older.isNotEmpty)
            OpsNote(
              tr(sheet, 'وكمان فيه ${older.length} أيام قبل كده ما اتقفلتش. تقدر تقفلها من نفس الشاشة.',
                  '${older.length} earlier days are not closed either. You can close them from the same screen.'),
              tone: OpsTone.warning,
            ),
        ],
        actions: [
          OpsButton(
            label: tr(sheet, 'اقفل يوم النهارده', 'Close today'),
            icon: Icons.lock_outline,
            onPressed: () => Navigator.pop(sheet, true),
          ),
          OpsButton(label: tr(sheet, 'رجوع', 'Back'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    await pushPage<void>(context, FinanceDayCloseScreen(day: today.isEmpty ? null : today));
    // رجع من شاشة القفل: نتأكد تاني (لو اتقفل بيخرج، لو لأ بيظهر الـ sheet تاني).
  }
}
