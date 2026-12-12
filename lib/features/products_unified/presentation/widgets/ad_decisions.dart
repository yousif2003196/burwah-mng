import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/decision_sheet.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// قرارات الإعلان اللي محتاجة سبب.
enum AdDecision { reject, suspend, requestEdit }

/// شيت واحد لرفض / تعليق / طلب تعديل، مفتوح على [initial].
Future<bool> decideAd(BuildContext context, ProductAd ad, AdDecision initial) {
  final api = sl<ProductsUnifiedApi>();
  final reasons = adReasons(context);
  // مسموح له بإيه (مدير الحركة بيحدد)، والقرار المطلوب متاح دايمًا لأن زراره ظهر.
  final choices = [
    for (final d in AdDecision.values)
      if (d == initial || _allowed(context, ad, d)) d,
  ];
  DecisionOption option(AdDecision d) => switch (d) {
        AdDecision.reject => DecisionOption(
            label: tr(context, 'رفض', 'Reject'),
            title: tr(context, 'رفض الإعلان', 'Reject the ad'),
            confirmLabel: tr(context, 'تأكيد الرفض', 'Confirm rejection'),
            danger: true,
            reasons: reasons,
            warning: tr(context, 'لو الإعلان عليه ترويج مدفوع، الفلوس بترجع للبائع عن طريق المالية.',
                'If the ad has a paid promotion, finance refunds the seller.'),
            submit: (reason) => api.decide(ad.id, 'reject', reason: reason),
          ),
        AdDecision.suspend => DecisionOption(
            label: tr(context, 'تعليق', 'Hold'),
            title: tr(context, 'تعليق الإعلان', 'Put the ad on hold'),
            confirmLabel: tr(context, 'تأكيد التعليق', 'Confirm hold'),
            reasons: reasons,
            submit: (reason) => api.decide(ad.id, 'suspend', reason: reason),
          ),
        AdDecision.requestEdit => DecisionOption(
            label: tr(context, 'طلب تعديل', 'Ask for edits'),
            title: tr(context, 'طلب تعديل من البائع', 'Ask the seller for edits'),
            confirmLabel: tr(context, 'إرسال طلب التعديل', 'Send request'),
            reasons: reasons,
            submit: (reason) => api.decide(ad.id, 'request_edit', reason: reason),
          ),
      };
  return showDecisionSheet(
    context,
    subject: '#${ad.number} · ${ad.title}',
    used: ad.used,
    initial: choices.indexOf(initial),
    options: [for (final d in choices) option(d)],
  );
}

bool _allowed(BuildContext context, ProductAd ad, AdDecision decision) => switch (decision) {
      AdDecision.reject => ad.status != 'approved' && context.can(Permission.reject),
      AdDecision.requestEdit => ad.status != 'approved',
      AdDecision.suspend => context.can(Permission.hold) || context.can(Permission.suspend),
    };

Future<bool> approveAd(BuildContext context, ProductAd ad) => confirmProductsAction(
      context,
      title: tr(context, 'قبول ونشر الإعلان', 'Approve and publish'),
      message: tr(context, '«${ad.title}» هيتنشر للناس على طول والبائع هيوصله إشعار.',
          '"${ad.title}" goes live now and the seller is notified.'),
      confirmLabel: tr(context, 'قبول ونشر', 'Approve'),
      submit: () => sl<ProductsUnifiedApi>().decide(ad.id, 'approve'),
    );

Future<bool> restoreAd(BuildContext context, ProductAd ad) => confirmProductsAction(
      context,
      title: tr(context, 'إعادة للمراجعة', 'Back to review'),
      message: ad.status == 'approved'
          ? tr(context, '«${ad.title}» هيتشال من السوق ويرجع لقايمة المراجعة لحد ما تقرر تاني.',
              '"${ad.title}" leaves the market and returns to the review list.')
          : tr(context, '«${ad.title}» هيرجع لقايمة المراجعة من الأول.', '"${ad.title}" returns to the review list.'),
      confirmLabel: tr(context, 'إعادة للمراجعة', 'Back to review'),
      submit: () => sl<ProductsUnifiedApi>().decide(ad.id, 'restore'),
    );

/// أزرار كارت المراجعة: قبول / طلب تعديل / رفض / ⋮ تعليق.
class AdCardActions extends StatelessWidget {
  const AdCardActions({super.key, required this.ad});
  final ProductAd ad;

  @override
  Widget build(BuildContext context) {
    if (!ad.pending) {
      return ProductAction(
        label: tr(context, 'إعادة للمراجعة', 'Back to review'),
        icon: Icons.undo_rounded,
        onPressed: () => restoreAd(context, ad),
      );
    }
    return Row(
      children: [
        if (context.can(Permission.accept)) ...[
          Expanded(
            child: ProductAction(
              label: tr(context, 'قبول', 'Approve'),
              solid: true,
              onPressed: () => approveAd(context, ad),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: ProductAction(
            label: tr(context, 'طلب تعديل', 'Ask edits'),
            onPressed: () => decideAd(context, ad, AdDecision.requestEdit),
          ),
        ),
        if (context.can(Permission.reject)) ...[
          const SizedBox(width: 8),
          Expanded(
            child: ProductAction(
              label: tr(context, 'رفض', 'Reject'),
              tone: OpsTone.danger,
              onPressed: () => decideAd(context, ad, AdDecision.reject),
            ),
          ),
        ],
        if (_allowed(context, ad, AdDecision.suspend))
          SizedBox(
            width: 36,
            child: PopupMenuButton<AdDecision>(
              padding: EdgeInsets.zero,
              tooltip: tr(context, 'المزيد', 'More'),
              icon: Icon(Icons.more_vert, color: noteText),
              onSelected: (d) => decideAd(context, ad, d),
              itemBuilder: (_) => [
                PopupMenuItem(value: AdDecision.suspend, child: Text(tr(context, 'تعليق الإعلان', 'Put on hold'))),
              ],
            ),
          ),
      ],
    );
  }
}
