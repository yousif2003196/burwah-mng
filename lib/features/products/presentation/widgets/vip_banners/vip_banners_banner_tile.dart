import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/vip_banner.dart';

class VipBannersBannerTile extends StatelessWidget {
  const VipBannersBannerTile({super.key, 
    required this.banner,
    required this.arabic,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  final VipBanner banner;
  final bool arabic;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final ends = banner.endsAt;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 7,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  banner.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => ColoredBox(
                    color: AppColors.surfaceLight,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
                if (!banner.isActive || banner.expired)
                  ColoredBox(
                    color: Colors.black54,
                    child: Center(
                      child: Text(
                        banner.expired
                            ? (arabic ? 'انتهى' : 'Expired')
                            : (arabic ? 'مخفي' : 'Hidden'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  banner.title,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                if (banner.offerText != null || banner.discountPercent != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (banner.offerText != null) banner.offerText!,
                      if (banner.discountPercent != null) '${banner.discountPercent}%',
                    ].join(' • '),
                    style: TextStyle(color: AppColors.warningDark, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  [
                    banner.advertisementId != null
                        ? (arabic
                            ? 'مرتبط بالإعلان #${banner.advertisementId}'
                            : 'Linked to ad #${banner.advertisementId}')
                        : (arabic ? 'صورة فقط (يفتح التفاصيل)' : 'Image only (opens details)'),
                    if (ends != null)
                      (arabic ? 'ينتهي ' : 'Ends ') + DateFormat('yyyy/MM/dd').format(ends),
                  ].join(' • '),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Switch(value: banner.isActive, onChanged: onToggle),
                    Text(
                      arabic ? 'ظاهر للمستخدمين' : 'Visible',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: arabic ? 'تعديل' : 'Edit',
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: arabic ? 'حذف' : 'Delete',
                      onPressed: onDelete,
                      icon: Icon(Icons.delete_outline, color: AppColors.dangerDark),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
