import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_products_api.dart';

/// Asks for the decision and returns the reason ('' for approve and revisit) or
/// null when cancelled.
Future<String?> askProductDecision(BuildContext context, String productName, String decision, {String? status}) async {
  if (decision == 'approve' || decision == 'reopen') {
    final approve = decision == 'approve';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(approve ? 'قبول المنتج' : 'إعادة مراجعة القرار',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: Text(approve
            ? '«$productName» هيظهر للعملاء في متجر التاجر ويوصله إشعار. متأكد؟'
            : status == 'approved'
                ? '«$productName» هيتشال من المتجر ويرجع لقيد المراجعة لحد قرارك الجديد.'
                : '«$productName» هيرجع لقيد المراجعة علشان تاخد فيه قرار جديد.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('إلغاء')),
          FilledButton(
            style: approve ? FilledButton.styleFrom(backgroundColor: AppColors.successDark) : null,
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(approve ? 'قبول' : 'إعادة للمراجعة'),
          ),
        ],
      ),
    );
    return ok == true ? '' : null;
  }

  final suspend = decision == 'suspend';
  final controller = TextEditingController();
  final presets = suspend
      ? const ['السعر محتاج مراجعة', 'المنتج مش متوفر', 'شكوى من العملاء على المنتج', 'الصورة محتاجة تتغير']
      : const ['الصورة مش واضحة أو مش للمنتج', 'الوصف ناقص أو مضلل', 'السعر غير منطقي', 'منتج مخالف لسياسة المنصة'];
  final reason = await showDialog<String>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setLocal) => AlertDialog(
        title: Text(suspend ? 'تعليق المنتج' : 'رفض المنتج',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                suspend
                    ? '«$productName» هيتشال من المتجر مؤقتًا. السبب هيوصل للتاجر، ولو عدّل المنتج هيرجع للمراجعة.'
                    : 'السبب هيوصل للتاجر، ولو عدّل «$productName» هيرجع للمراجعة.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in presets)
                    ActionChip(
                      label: Text(p, style: const TextStyle(fontSize: 11)),
                      onPressed: () => setLocal(() => controller.text = p),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                onChanged: (_) => setLocal(() {}),
                decoration: InputDecoration(
                  hintText: suspend ? 'سبب التعليق' : 'سبب الرفض',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: suspend ? AppColors.warningDark : AppColors.dangerDark),
            onPressed: controller.text.trim().isEmpty ? null : () => Navigator.of(dialog).pop(controller.text.trim()),
            child: Text(suspend ? 'تعليق' : 'رفض'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return reason;
}

/// Runs the decision and returns true when it ran.
Future<bool> runProductDecision(BuildContext context, int id, String name, String decision, {String? status}) async {
  final reason = await askProductDecision(context, name, decision, status: status);
  if (reason == null || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  void toast(String m) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  try {
    final message = await MerchantProductsApi.decide(id, decision, reason: reason.isEmpty ? null : reason);
    toast(message.isEmpty ? 'تم تسجيل القرار' : message);
    return true;
  } on Object catch (error) {
    toast(merchantProductsServerMessage(error, 'تعذر تسجيل القرار'));
    return false;
  }
}
