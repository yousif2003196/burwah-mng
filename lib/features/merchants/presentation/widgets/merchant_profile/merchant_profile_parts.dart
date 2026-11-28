import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class MerchantProfileWalletCard extends StatelessWidget {
  const MerchantProfileWalletCard({super.key, 
    required this.l10n,
    required this.openWallet,
  });

  final AppLocalizations l10n;
  final void Function() openWallet;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: openWallet,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: MotionIcon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.info,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.merchantProfileBalanceTitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  CountText(
                    '${l10n.merchantProfileBalance} ${l10n.finRequestCurrency}',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    l10n.merchantProfileBalanceDetails,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: l10n.merchantProfileWalletDetails,
              onPressed: openWallet,
              icon: const MotionIcon(Icons.arrow_back, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class MerchantProfileDocumentTile extends StatelessWidget {
  const MerchantProfileDocumentTile({super.key, 
    required this.l10n,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.id,
    this.trailing,
    required this.showDocumentDetails,
  });

  final AppLocalizations l10n;
  final IconData icon;
  final String title;
  final String subtitle;
  final String id;
  final String? trailing;
  final Future<void> Function(AppLocalizations, String) showDocumentDetails;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          merchantProfileDocumentIcon(icon),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 4),
            merchantProfilePill(trailing, AppColors.surfaceHighlight, AppColors.textSecondary),
          ],
          const SizedBox(width: 4),
          TextButton(
            onPressed: () => showDocumentDetails(l10n, id),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(l10n.merchantProfileOpenDocument),
          ),
        ],
      ),
    );
  }
}

class MerchantProfilePreferences extends StatelessWidget {
  const MerchantProfilePreferences({super.key, 
    required this.l10n,
    required this.data,
    required this.isLoading,
    required this.isSaving,
    required this.loadError,
    required this.updatePreference,
    required this.load,
  });

  final AppLocalizations l10n;
  final MerchantProfileMerchantProfileData data;
  final bool isLoading;
  final bool isSaving;
  final Object? loadError;
  final Future<void> Function({required String setting, required bool value}) updatePreference;
  final Future<void> Function() load;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          merchantProfilePreferenceRow(
            icon: Icons.access_time,
            title: l10n.merchantProfileAvailability,
            subtitle: l10n.merchantProfileAvailabilitySubtitle,
            value: data.fieldAvailability,
            onChanged: isLoading || isSaving || loadError != null
                ? null
                : (value) => updatePreference(
                      setting: 'fieldAvailability',
                      value: value,
                    ),
            toggleKey: const ValueKey('merchant_profile_availability_toggle'),
          ),
          Divider(height: 1, color: AppColors.surfaceHighlight),
          merchantProfilePreferenceRow(
            icon: Icons.campaign_outlined,
            title: l10n.merchantProfileDirectNotifications,
            subtitle: l10n.merchantProfileNotificationsSubtitle,
            value: data.directAdNotifications,
            onChanged: isLoading || isSaving || loadError != null
                ? null
                : (value) => updatePreference(
                      setting: 'directAdNotifications',
                      value: value,
                    ),
            toggleKey: const ValueKey('merchant_profile_notifications_toggle'),
          ),
          if (loadError != null) ...[
            Divider(height: 1, color: AppColors.surfaceHighlight),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.merchantProfileLoadError),
              trailing: TextButton(
                onPressed: load,
                child: Text(l10n.merchantProfileRetry),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const merchantProfileStorageKey = 'merchant_profile_data_v1';

Widget merchantProfileSectionHeading(
  String title,
  IconData icon,
  Color color, {
  String? trailing,
}) {
  return Row(
    children: [
      MotionIcon(icon, size: 9, color: color),
      const SizedBox(width: 5),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.ink,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 8),
        Text(
          trailing,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.info, fontSize: 11),
        ),
      ],
    ],
  );
}

Widget merchantProfileDocumentIcon(IconData icon) {
  return Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(10),
    ),
    child: MotionIcon(icon, color: AppColors.ink, size: 21),
  );
}

Widget merchantProfilePreferenceRow({
  required IconData icon,
  required String title,
  required String subtitle,
  required bool value,
  required ValueChanged<bool>? onChanged,
  required Key toggleKey,
}) {
  return Row(
    children: [
      merchantProfileDocumentIcon(icon),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 6),
      Switch(
        key: toggleKey,
        value: value,
        onChanged: onChanged,
        activeTrackColor: AppColors.info,
      ),
    ],
  );
}

Widget merchantProfileActivity({
  required IconData icon,
  required String title,
  required String subtitle,
  required String time,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        merchantProfileDocumentIcon(icon),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            time,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget merchantProfilePill(
  String label,
  Color background,
  Color foreground, {
  IconData? icon,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          MotionIcon(icon, size: 11, color: foreground),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class MerchantProfileMerchantProfileData {
  final bool fieldAvailability;
  final bool directAdNotifications;
  final List<MerchantProfileMerchantProfileActivity> activities;

  const MerchantProfileMerchantProfileData({
    this.fieldAvailability = false,
    this.directAdNotifications = false,
    this.activities = const [],
  });

  factory MerchantProfileMerchantProfileData.fromJson(Map<String, dynamic> json) {
    return MerchantProfileMerchantProfileData(
      fieldAvailability: json['fieldAvailability'] as bool? ?? false,
      directAdNotifications: json['directAdNotifications'] as bool? ?? false,
      activities: (json['activities'] as List<dynamic>? ?? const [])
          .map(
            (activity) => MerchantProfileMerchantProfileActivity.fromJson(
              activity as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
    );
  }

  MerchantProfileMerchantProfileData withPreferenceChange({
    required String setting,
    required bool value,
    required DateTime occurredAt,
  }) {
    return MerchantProfileMerchantProfileData(
      fieldAvailability:
          setting == 'fieldAvailability' ? value : fieldAvailability,
      directAdNotifications:
          setting == 'directAdNotifications' ? value : directAdNotifications,
      activities: [
        MerchantProfileMerchantProfileActivity(
          setting: setting,
          enabled: value,
          occurredAt: occurredAt,
        ),
        ...activities,
      ].take(100).toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => {
        'fieldAvailability': fieldAvailability,
        'directAdNotifications': directAdNotifications,
        'activities': activities.map((activity) => activity.toJson()).toList(),
      };
}

class MerchantProfileMerchantProfileActivity {
  final String setting;
  final bool enabled;
  final DateTime occurredAt;

  const MerchantProfileMerchantProfileActivity({
    required this.setting,
    required this.enabled,
    required this.occurredAt,
  });

  factory MerchantProfileMerchantProfileActivity.fromJson(Map<String, dynamic> json) {
    return MerchantProfileMerchantProfileActivity(
      setting: json['setting'] as String,
      enabled: json['enabled'] as bool,
      occurredAt: DateTime.parse(json['occurredAt'] as String),
    );
  }

  Map<String, Object> toJson() => {
        'setting': setting,
        'enabled': enabled,
        'occurredAt': occurredAt.toIso8601String(),
      };
}
