import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_ad.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class WasalnyAdPermissionBanner extends StatelessWidget {
  final String text;

  const WasalnyAdPermissionBanner({super.key, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceHighlight,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            MotionIcon(Icons.lock_outline, color: AppColors.ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ),
            MotionIcon(Icons.shield_outlined, color: AppColors.ink),
          ],
        ),
      );
}

class WasalnyAdSellerCard extends StatelessWidget {
  final WasalnyAd ad;
  final String seller;
  final AppLocalizations l10n;
  final bool showContactActions;
  final VoidCallback onChat;

  const WasalnyAdSellerCard({super.key, 
    required this.ad,
    required this.seller,
    required this.l10n,
    required this.showContactActions,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                MotionIcon(Icons.lock_person_outlined,
                    color: AppColors.textSecondary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.wasalnyAdDetailsReadOnly,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        seller,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${l10n.wasalnyAdDetailsSubmitted}: ${DateFormat('yyyy/MM/dd - HH:mm').format(ad.submittedAt)}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                      if (ad.isSellerPremium) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warningBorder,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            l10n.wasalnyPremiumCustomer,
                            style: TextStyle(
                              color: AppColors.warningDark,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.surface,
                      child: MotionIcon(Icons.person_outline,
                          color: AppColors.ink),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      l10n.wasalnyAdDetailsSellerVerified,
                      style: TextStyle(
                        color: AppColors.info,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (showContactActions) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: AppColors.cardBorder),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('chat-with-seller-button'),
                      onPressed: onChat,
                      icon: const MotionIcon(Icons.chat_bubble_outline, size: 16),
                      label: Text(
                        l10n.wasalnyChatWithSeller,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
}

class WasalnyAdPhotoGallery extends StatelessWidget {
  final WasalnyAd ad;
  final AppLocalizations l10n;

  const WasalnyAdPhotoGallery({super.key, required this.ad, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final labels = [
      l10n.wasalnyAdDetailsFront,
      l10n.wasalnyAdDetailsControls,
      l10n.wasalnyAdDetailsLens,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.wasalnyAdDetailsImageGallery,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            WasalnyAdPill(
              label: l10n.wasalnyAdDetailsPhotosCount(
                ad.photoCount,
                ad.photoCount,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (ad.imageUrls.isNotEmpty)
          SizedBox(
            height: 170,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ad.imageUrls.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: AspectRatio(
                  aspectRatio: 0.9,
                  child: Image.network(
                    ad.imageUrls[i],
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => ColoredBox(
                      color: AppColors.surfaceLight,
                      child: const Center(
                        child: Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
        else if (ad.photoCount == 0)
          Text(
            'لا توجد صور مرفقة بالإعلان',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          )
        else
          Row(
            children: [
              for (var index = 0; index < labels.length; index++) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(
                  child: _PhotoPlaceholder(label: labels[index], index: index),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  final String label;
  final int index;

  const _PhotoPlaceholder({required this.label, required this.index});

  @override
  Widget build(BuildContext context) {
    final colors = [
      AppColors.textPrimary,
      AppColors.infoDark,
      AppColors.textPrimary,
    ];
    return AspectRatio(
      aspectRatio: 0.9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors[index], AppColors.primaryDark],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MotionIcon(
                index == 1 ? Icons.camera_outlined : Icons.camera_alt_outlined,
                color: Colors.white.withValues(alpha: 0.86),
                size: 54,
              ),
              Positioned(
                left: 7,
                top: 7,
                child: CircleAvatar(
                  radius: 12,
                  backgroundColor: AppColors.dangerDark,
                  child: MotionIcon(
                    Icons.delete_outline,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
              Positioned(
                left: 5,
                right: 5,
                bottom: 6,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WasalnyAdInfoPanel extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const WasalnyAdInfoPanel({super.key, 
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: AppPalette.overlay0A000000,
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                MotionIcon(icon, color: AppColors.ink, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                MotionIcon(Icons.lock_outline,
                    color: AppColors.textMuted, size: 15),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class WasalnyAdReadOnlyValue extends StatelessWidget {
  final IconData icon;
  final String value;

  const WasalnyAdReadOnlyValue({super.key, required this.icon, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            MotionIcon(icon, color: AppColors.textSecondary, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: CountText(
                value,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            MotionIcon(Icons.expand_more, color: AppColors.textSecondary),
          ],
        ),
      );
}

class WasalnyAdPill extends StatelessWidget {
  final String label;

  const WasalnyAdPill({super.key, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.infoBorder,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
}

class WasalnyAdDetailActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  const WasalnyAdDetailActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 50,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: MotionIcon(icon, size: 19),
          label: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: background,
            foregroundColor: foreground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
        ),
      );
}
