import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/request_details/request_details_parts.dart';

class RequestDetailsServiceWorkCard extends StatelessWidget {
  const RequestDetailsServiceWorkCard({super.key, 
    required this.l10n,
    required this.description,
    required this.location,
    required this.photoUrls,
  });

  final AppLocalizations l10n;
  final String description;
  final String location;
  final List<String> photoUrls;

  @override
  Widget build(BuildContext context) {
    return RequestDetailsDetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RequestDetailsSectionTitle(
            icon: Icons.home_repair_service_outlined,
            title: l10n.servicesRequestWorkDetailsTitle,
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MotionIcon(
                Icons.location_on_outlined,
                color: AppColors.infoDark,
                size: 19,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.servicesRequestLocationLabel,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      location,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (photoUrls.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              l10n.servicesRequestPhotosTitle,
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 110,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photoUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) => ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    photoUrls[index],
                    width: 130,
                    height: 110,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 130,
                      height: 110,
                      color: AppColors.surfaceLight,
                      alignment: Alignment.center,
                      child: MotionIcon(
                        Icons.broken_image_outlined,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Text(
              l10n.servicesRequestNoPhotos,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
