import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/data/models/merchant_product_item.dart';

String merchantProductAgo(DateTime? d) {
  if (d == null) return '—';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'دلوقتي';
  if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
  if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
  return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
}

String merchantProductMoney(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

({String label, Color fg, Color bg, IconData icon}) merchantProductStatusLook(String status) => switch (status) {
      'approved' => (label: 'ظاهر للعملاء', fg: AppColors.successDark, bg: AppColors.successLight, icon: Icons.check_circle_outline),
      'rejected' => (label: 'مرفوض', fg: AppColors.dangerDark, bg: AppColors.dangerLight, icon: Icons.cancel_outlined),
      'suspended' => (label: 'معلّق', fg: AppColors.warningDark, bg: AppColors.warningLight, icon: Icons.pause_circle_outline),
      _ => (label: 'قيد المراجعة', fg: AppColors.infoDark, bg: AppColors.infoLight, icon: Icons.hourglass_top_rounded),
    };

class MerchantProductsFilterChip extends StatelessWidget {
  const MerchantProductsFilterChip({super.key, required this.label, required this.count, required this.selected, required this.onTap, this.alert = false});

  final String label;
  final int count;
  final bool selected;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryDark : AppColors.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? AppColors.primaryDark : AppColors.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                )),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: alert ? AppColors.danger : (selected ? Colors.white24 : AppColors.surfaceHighlight),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text('$count',
                    style: TextStyle(
                      color: alert || selected ? Colors.white : AppColors.ink,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    )),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class MerchantProductsEmpty extends StatelessWidget {
  const MerchantProductsEmpty({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ],
      ),
    );
  }
}

class MerchantProductStatusPill extends StatelessWidget {
  const MerchantProductStatusPill(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final look = merchantProductStatusLook(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: look.bg, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(look.icon, size: 12, color: look.fg),
          const SizedBox(width: 4),
          Text(look.label, style: TextStyle(color: look.fg, fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class MerchantProductThumb extends StatelessWidget {
  const MerchantProductThumb({super.key, required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = Center(child: Icon(Icons.inventory_2_outlined, color: AppColors.textMuted, size: 28));
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? placeholder
          : Image.network(url!, fit: BoxFit.cover, errorBuilder: (context, error, stack) => placeholder),
    );
  }
}

/// Decision buttons by product status.
class MerchantProductActions extends StatelessWidget {
  const MerchantProductActions({super.key, required this.status, required this.busy, required this.onDecide});

  final String status;
  final bool busy;
  final ValueChanged<String> onDecide;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    Widget filled(String label, Color color, String decision) => Expanded(
          child: FilledButton(
            onPressed: () => onDecide(decision),
            style: FilledButton.styleFrom(
              backgroundColor: color,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        );
    Widget outlined(String label, Color color, String decision) => Expanded(
          child: OutlinedButton(
            onPressed: () => onDecide(decision),
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        );
    final buttons = switch (status) {
      'pending' => [
          filled('قبول', AppColors.successDark, 'approve'),
          outlined('تعليق', AppColors.warningDark, 'suspend'),
          outlined('رفض', AppColors.dangerDark, 'reject'),
        ],
      'approved' => [
          outlined('تعليق', AppColors.warningDark, 'suspend'),
          outlined('رفض', AppColors.dangerDark, 'reject'),
          outlined('إعادة مراجعة', AppColors.infoDark, 'reopen'),
        ],
      _ => [
          filled('قبول', AppColors.successDark, 'approve'),
          outlined('إعادة مراجعة', AppColors.infoDark, 'reopen'),
        ],
    };
    return Row(
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          buttons[i],
        ],
      ],
    );
  }
}

class MerchantProductCard extends StatelessWidget {
  const MerchantProductCard({super.key, 
    required this.item,
    required this.showMerchant,
    required this.busy,
    required this.onOpen,
    required this.onDecide,
  });

  final MerchantProductItem item;
  final bool showMerchant;
  final bool busy;
  final VoidCallback onOpen;
  final ValueChanged<String> onDecide;

  @override
  Widget build(BuildContext context) {
    final discounted = item.originalPrice != null && item.originalPrice! > item.price;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MerchantProductThumb(url: item.imageUrl),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold)),
                            ),
                            const SizedBox(width: 6),
                            MerchantProductStatusPill(item.status),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (showMerchant)
                          Row(
                            children: [
                              Icon(Icons.storefront_outlined, size: 13, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(item.merchantName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                              ),
                            ],
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text('${merchantProductMoney(item.price)} ج.م',
                                style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.w800)),
                            if (discounted) ...[
                              const SizedBox(width: 6),
                              Text('${merchantProductMoney(item.originalPrice!)} ج.م',
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 11,
                                    decoration: TextDecoration.lineThrough,
                                  )),
                            ],
                            const Spacer(),
                            Text(
                              item.status == 'pending' ? merchantProductAgo(item.submittedAt) : merchantProductAgo(item.reviewedAt ?? item.submittedAt),
                              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [if (item.section != null) item.section!, 'المخزون: ${item.stock}'].join(' • '),
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (item.reason != null) ...[
                const SizedBox(height: 10),
                MerchantProductReasonBox(status: item.status, reason: item.reason!),
              ],
              const SizedBox(height: 10),
              MerchantProductActions(status: item.status, busy: busy, onDecide: onDecide),
            ],
          ),
        ),
      ),
    );
  }
}

class MerchantProductReasonBox extends StatelessWidget {
  const MerchantProductReasonBox({super.key, required this.status, required this.reason});

  final String status;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final look = merchantProductStatusLook(status);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: look.bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: look.fg),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${status == 'suspended' ? 'سبب التعليق' : 'سبب الرفض'}: $reason',
              style: TextStyle(color: look.fg, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
