import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

({String label, OpsTone tone}) adStatusStyle(BuildContext context, String status) => switch (status) {
      'edit' => (label: tr(context, 'مستني تعديل', 'Needs edits'), tone: OpsTone.warning),
      'approved' => (label: tr(context, 'اتقبل', 'Approved'), tone: OpsTone.success),
      'rejected' => (label: tr(context, 'اترفض', 'Rejected'), tone: OpsTone.danger),
      'suspended' => (label: tr(context, 'متعلّق', 'On hold'), tone: OpsTone.warning),
      _ => (label: tr(context, 'قيد المراجعة', 'In review'), tone: OpsTone.neutral),
    };

class PlanBadge extends StatelessWidget {
  const PlanBadge({super.key, required this.vip});
  final bool vip;

  @override
  Widget build(BuildContext context) => vip
      ? const OpsBadge('VIP', tone: OpsTone.warning, icon: Icons.workspace_premium_outlined)
      : OpsBadge(tr(context, 'مميز', 'Featured'), icon: Icons.star_outline_rounded);
}

/// كارت الإعلان في المراجعة والأرشيف.
class ProductAdCard extends StatelessWidget {
  const ProductAdCard({super.key, required this.ad, required this.onTap, this.footer, this.showStatus = false});

  final ProductAd ad;
  final VoidCallback onTap;
  final Widget? footer;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final status = adStatusStyle(context, ad.status);
    return OpsCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(url: ad.imageUrl, count: ad.imageCount),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CardTopLine(
                      badges: [
                        ConditionBadge(used: ad.used),
                        if (showStatus) OpsBadge(status.label, tone: status.tone),
                        if (ad.late) OpsBadge(tr(context, 'متأخر', 'Late'), tone: OpsTone.danger),
                        if (ad.promotionPlan != 'Free') PlanBadge(vip: ad.promotionPlan.toUpperCase() == 'VIP'),
                      ],
                      trailing: ago(context, showStatus ? ad.reviewedAt ?? ad.createdAt : ad.createdAt),
                    ),
                    const SizedBox(height: 5),
                    Text(ad.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                    Text(egp(context, ad.price), style: cardPriceStyle),
                    Text(
                      [ad.category, ad.sellerName, if (ad.city.isNotEmpty) ad.city else ad.governorate]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: cardMetaStyle,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ad.reviewNote.isNotEmpty) ...[
            const SizedBox(height: 10),
            OpsNote(ad.reviewNote, tone: status.tone, margin: EdgeInsets.zero),
          ],
          if (footer != null) ...[const SizedBox(height: 10), footer!],
        ],
      ),
    );
  }
}
