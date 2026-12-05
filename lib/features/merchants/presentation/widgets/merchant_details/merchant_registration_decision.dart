import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_supervisor_local_store.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// حوارات قرار تسجيل التاجر (قبول / طلب بيانات / رفض)، مشتركة بين
/// شاشة التسجيلات وصفحة معلومات التاجر.
abstract final class MerchantRegistrationDialogs {
  static const requestInfoPresets = <String>[
    'صورة السجل التجاري مش واضحة',
    'العنوان ناقص',
    'صورة المحل مش واضحة',
    'رقم الموبايل غير صحيح',
  ];

  static const rejectPresets = <String>[
    'بيانات غير صحيحة',
    'نشاط مخالف لسياسة المنصة',
    'المحل مكرر على المنصة',
  ];

  static Future<bool> confirmApprove(BuildContext context, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('قبول التاجر'),
        content: Text('«$name» هيتفعّل ويقدر يبدأ يضيف منتجات ويستقبل طلبات. متأكد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('قبول'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// بيرجع السبب المكتوب، أو null لو المشرف لغى.
  static Future<String?> askReason(
    BuildContext context,
    String title,
    List<String> presets,
  ) async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('الكلام ده هيوصل للتاجر.',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final p in presets)
                      ActionChip(
                        label: Text(p, style: const TextStyle(fontSize: 11)),
                        onPressed: () => setLocal(() => controller.text = p),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) => setLocal(() {}),
                    decoration: const InputDecoration(hintText: 'اكتب السبب / الملاحظة'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              FilledButton(
                onPressed: controller.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(ctx, controller.text.trim()),
                child: const Text('تأكيد'),
              ),
            ],
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }
}

/// شريط ثابت تحت صفحة معلومات التاجر لتاجر لسه مستني مراجعة التسجيل.
///
/// بعد أي قرار ناجح بيقفل الصفحة ويرجّع رسالة النجاح للشاشة اللي فتحتها.
class MerchantRegistrationDecisionBar extends StatefulWidget {
  const MerchantRegistrationDecisionBar({
    super.key,
    required this.merchantId,
    required this.merchantName,
    this.note,
  });

  final int merchantId;
  final String merchantName;

  /// المطلوب من التاجر قبل كده (لو الطلب "بانتظار استكمال").
  final String? note;

  @override
  State<MerchantRegistrationDecisionBar> createState() =>
      _MerchantRegistrationDecisionBarState();
}

class _MerchantRegistrationDecisionBarState
    extends State<MerchantRegistrationDecisionBar> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      // يحدّث عدادات وقائمة صفحة التجار.
      MerchantSupervisorLocalStore.revision.value++;
      if (mounted) Navigator.of(context).pop(done);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(MerchantsApi.messageOf(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve() async {
    if (!await MerchantRegistrationDialogs.confirmApprove(context, widget.merchantName)) return;
    await _run(() => MerchantsApi.approve(widget.merchantId), 'تم قبول التاجر');
  }

  Future<void> _requestInfo() async {
    final reason = await MerchantRegistrationDialogs.askReason(
      context,
      'المطلوب من التاجر',
      MerchantRegistrationDialogs.requestInfoPresets,
    );
    if (reason == null) return;
    await _run(
      () => MerchantsApi.requestInfo(widget.merchantId, reason),
      'تم طلب استكمال البيانات',
    );
  }

  Future<void> _reject() async {
    final reason = await MerchantRegistrationDialogs.askReason(
      context,
      'سبب الرفض',
      MerchantRegistrationDialogs.rejectPresets,
    );
    if (reason == null) return;
    await _run(() => MerchantsApi.reject(widget.merchantId, reason), 'تم رفض التسجيل');
  }

  @override
  Widget build(BuildContext context) {
    final note = widget.note?.trim();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'التاجر ده لسه مستني مراجعة التسجيل',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (note != null && note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'المطلوب من التاجر: $note',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.warningDark, fontSize: 12),
                ),
              ],
              const SizedBox(height: 8),
              if (_busy)
                const Center(
                  child: SizedBox.square(
                    dimension: 44,
                    child: Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else
                Row(children: [
                  if (context.can(Permission.accept)) Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.successDark,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: _approve,
                      child: const Text('قبول'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (context.can(Permission.hold)) Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                      onPressed: _requestInfo,
                      child: const Text('طلب بيانات'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (context.can(Permission.reject)) Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.dangerDark,
                        side: BorderSide(color: AppColors.dangerDark),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: _reject,
                      child: const Text('رفض'),
                    ),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}
