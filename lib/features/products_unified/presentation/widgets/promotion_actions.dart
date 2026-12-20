import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products/data/datasources/product_promotion_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/decision_sheet.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

ProductPromotionApiDataSource promotionsApi() =>
    ProductPromotionApiDataSource(apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'));

extension PromotionPlan on ProductPromotionRequest {
  bool get isVip => packageKey == 'premium';
}

/// صفحة حساب صاحب الإعلان (userId، الاسم). الإدارة بس بتبعتها، فالمشرفين مايشوفوهاش.
typedef OwnerProfileBuilder = Widget Function(int userId, String name);

/// سطر التوقيت للمتابعة: دوره في طابور VIP، أو فاضل قد إيه على الترويج الشغال.
String promotionTimingText(BuildContext context, ProductPromotionRequest r) {
  if (r.status != ProductPromotionStatus.active) return '';
  final area = (r.governorate ?? '').isEmpty ? tr(context, 'من غير محافظة', 'no governorate') : r.governorate!;
  if (r.adWaiting) {
    final place = r.queuePosition;
    return place == null
        ? tr(context, 'في طابور VIP · $area', 'In the VIP queue · $area')
        : place == 1
            ? tr(context, 'عليه الدور في طابور $area', 'Next in the $area queue')
            : tr(context, 'رقم $place في طابور $area', 'No. $place in the $area queue');
  }
  final left = r.endsAt?.difference(DateTime.now());
  if (left == null || left.isNegative) return '';
  if (left.inDays >= 1) return tr(context, 'شغال · فاضل ${daysText(context, left.inDays)}', 'Running · ${left.inDays} d left');
  if (left.inHours >= 1) return tr(context, 'شغال · فاضل ${left.inHours} ساعة', 'Running · ${left.inHours} h left');
  return tr(context, 'شغال · فاضل ${left.inMinutes} دقيقة', 'Running · ${left.inMinutes} min left');
}

String daysText(BuildContext context, int days) => switch (days) {
      1 => tr(context, 'يوم', '1 day'),
      2 => tr(context, 'يومين', '2 days'),
      <= 10 => tr(context, '$days أيام', '$days days'),
      _ => tr(context, '$days يوم', '$days days'),
    };

class PromotionStatusBadge extends StatelessWidget {
  const PromotionStatusBadge({super.key, required this.request});
  final ProductPromotionRequest request;

  @override
  Widget build(BuildContext context) => switch (request.status) {
        ProductPromotionStatus.pending => OpsBadge(tr(context, 'مستني قرارك', 'Pending')),
        ProductPromotionStatus.active => request.adWaiting
            ? OpsBadge(tr(context, 'مستني مكان VIP', 'Waiting for a VIP place'), tone: OpsTone.warning)
            : OpsBadge(tr(context, 'نشط', 'Active'), tone: OpsTone.success),
        ProductPromotionStatus.rejected => OpsBadge(tr(context, 'اترفض', 'Rejected'), tone: OpsTone.danger),
        ProductPromotionStatus.suspended => OpsBadge(tr(context, 'موقوف', 'Suspended'), tone: OpsTone.danger),
        ProductPromotionStatus.expired => OpsBadge(tr(context, 'خلصت مدته', 'Ended')),
      };
}

/// أماكن VIP في محافظة: كام مكان مشغول من الكل.
class VipCapacityBar extends StatelessWidget {
  const VipCapacityBar({super.key, required this.name, required this.running, required this.limit, this.waiting = 0});

  final String name;
  final int running;
  final int limit;
  final int waiting;

  @override
  Widget build(BuildContext context) {
    final full = limit > 0 && running >= limit;
    final area = name.isEmpty ? tr(context, 'من غير محافظة', 'no governorate') : name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, 'أماكن VIP في $area: $running من $limit مشغولين', 'VIP places in $area: $running of $limit taken'),
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            minHeight: 7,
            value: limit == 0 ? 0 : (running / limit).clamp(0.0, 1.0),
            color: full ? AppColors.warning : AppColors.success,
            backgroundColor: AppColors.surfaceHighlight,
          ),
        ),
        if (waiting > 0) ...[
          const SizedBox(height: 5),
          Text(tr(context, '$waiting مستنيين مكان يفضى', '$waiting waiting for a place'), style: cardMetaStyle),
        ],
      ],
    );
  }
}

/// [ProductPromotionApiDataSource] بيرمي StateError برسالة السيرفر.
Future<ActionResult> promotionAction(Future<void> Function() call, {String message = ''}) async {
  try {
    await call();
    return (ok: true, message: message);
  } on StateError catch (error) {
    return (ok: false, message: error.message);
  }
}

Future<bool> approvePromotion(BuildContext context, ProductPromotionRequest r) {
  final done = tr(context, 'اتعتمد الترويج والبائع وصله إشعار', 'Promotion approved');
  final full = r.isVip && r.vipLimitHere != null && (r.vipRunningHere ?? 0) >= r.vipLimitHere!;
  return confirmProductsAction(
    context,
    title: tr(context, 'اعتماد الترويج', 'Approve the promotion'),
    message: [
      '«${r.productNameAr}» · ${egp(context, r.amount)} · ${daysText(context, r.durationDays)}.',
      if (r.adPendingReview)
        tr(context, 'الإعلان نفسه لسه تحت المراجعة: اعتماد الترويج هينشره كمان.',
            'The ad is still in review: approving also publishes it.'),
      if (full)
        tr(context, 'أماكن VIP في المحافظة مليانة، فهيستنى لحد ما يفضى مكان والمدة تبدأ وقتها.',
            'VIP places are full: it waits for a free one and its days start then.'),
      if (!r.paidFromWallet)
        tr(context, 'اتأكد من مرجع الدفع: ${r.paymentNote ?? ''}', 'Check the payment reference: ${r.paymentNote ?? ''}'),
    ].join('\n'),
    confirmLabel: tr(context, 'اعتماد', 'Approve'),
    submit: () => promotionAction(() => promotionsApi().approve(r.id), message: done),
  );
}

Future<bool> rejectPromotion(BuildContext context, ProductPromotionRequest r) {
  final done = tr(context, 'اترفض الترويج ووصل السبب للبائع', 'Promotion rejected');
  return showDecisionSheet(
    context,
    subject: '#${r.adReference} · ${r.productNameAr}',
    used: r.used,
    options: [
      DecisionOption(
        label: tr(context, 'رفض الترويج', 'Reject the promotion'),
        confirmLabel: tr(context, 'تأكيد الرفض', 'Confirm rejection'),
        danger: true,
        reasons: adReasons(context),
        warning: tr(context, 'المبلغ المدفوع بيرجع للبائع عن طريق المالية.', 'Finance refunds the paid amount.'),
        submit: (reason) => promotionAction(() => promotionsApi().reject(r.id, reason: reason), message: done),
      ),
    ],
  );
}

Future<bool> suspendPromotion(BuildContext context, ProductPromotionRequest r) {
  final done = tr(context, 'اتوقف الترويج', 'Promotion suspended');
  DecisionOption option({required bool refund}) => DecisionOption(
        label: refund ? tr(context, 'مع استرداد', 'With refund') : tr(context, 'من غير استرداد', 'No refund'),
        title: tr(context, 'تعليق الترويج', 'Suspend the promotion'),
        confirmLabel: tr(context, 'تأكيد التعليق', 'Confirm'),
        danger: true,
        reasons: adReasons(context),
        warning: refund
            ? tr(context, 'الترويج هيقف دلوقتي، والمبلغ بيتبعت للمالية عشان يرجع للبائع.',
                'The promotion stops now and finance refunds the seller.')
            : tr(context, 'الترويج هيقف دلوقتي والبائع مش هيرجعله فلوس.', 'The promotion stops now without a refund.'),
        submit: (reason) =>
            promotionAction(() => promotionsApi().suspend(r.id, reason: reason, refund: refund), message: done),
      );
  return showDecisionSheet(
    context,
    subject: '#${r.adReference} · ${r.productNameAr}',
    used: r.used,
    options: [option(refund: true), option(refund: false)],
  );
}
