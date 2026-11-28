import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/request_details/request_details_parts.dart';

class RequestDetailsRequestHeader extends StatelessWidget {
  const RequestDetailsRequestHeader({super.key, 
    required this.l10n,
    required this.isArabic,
    required this.requestedAt,
    required this.reference,
    required this.provider,
    required this.service,
    required this.icon,
    required this.openContact,
    required this.phone,
  });

  final AppLocalizations l10n;
  final bool isArabic;
  final String requestedAt;
  final String reference;
  final String provider;
  final String service;
  final IconData icon;
  final Future<void> Function(Uri, AppLocalizations) openContact;
  final String phone;

  @override
  Widget build(BuildContext context) {
    return RequestDetailsDetailCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        requestedAt,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    MotionIcon(
                      Icons.access_time,
                      color: AppColors.textSecondary,
                      size: 13,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              RequestDetailsPill(
                label: l10n.servicesUnderReview,
                background: AppColors.infoBorder,
                foreground: AppColors.infoDark,
              ),
              const SizedBox(width: 7),
              RequestDetailsPill(
                label: '#$reference',
                background: AppColors.primaryDark,
                foreground: Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      provider,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      service,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: AppColors.blueFill,
                  border: AppColors.blueEdge,
                  boxShadow: AppColors.blueGlow,
                  color: AppColors.primaryDark,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: MotionIcon(icon, color: Colors.white, size: 25),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: RequestDetailsContactButton(
                  label: l10n.servicesCallPhone,
                  icon: Icons.call_outlined,
                  onTap: () => openContact(
                    Uri(scheme: 'tel', path: phone),
                    l10n,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RequestDetailsContactButton(
                  label: l10n.servicesContactWhatsApp,
                  icon: Icons.chat_outlined,
                  onTap: () => openContact(
                    Uri.https(
                      'wa.me',
                      phone.replaceAll(RegExp(r'[^0-9]'), ''),
                    ),
                    l10n,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class RequestDetailsContactButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const RequestDetailsContactButton({super.key, 
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: MotionIcon(icon, size: 17, color: AppColors.infoDark),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.surfaceLight,
          foregroundColor: AppColors.textPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          textStyle: const TextStyle(fontSize: 12),
        ),
      ),
    );
  }
}
