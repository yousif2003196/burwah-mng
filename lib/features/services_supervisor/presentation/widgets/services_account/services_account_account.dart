import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_parts.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_account/services_account_parts.dart';

class ServicesAccountAccount extends StatelessWidget {
  const ServicesAccountAccount({super.key, 
    required this.l10n,
    required this.data,
    required this.isSaving,
    required this.editProfile,
    required this.updatePreference,
    required this.confirmLogout,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final ServicesAccountAccountData data;
  final bool isSaving;
  final Future<void> Function(AppLocalizations) editProfile;
  final Future<void> Function({required bool assignments, required bool complaints, required bool system}) updatePreference;
  final Future<void> Function(AppLocalizations) confirmLogout;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final displayName =
        data.name.isEmpty ? l10n.servicesProfileName : data.name;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ScrollFx(child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: AppColors.surfaceLight,
                child: MotionIcon(
                  Icons.person_outline,
                  size: 38,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                displayName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                l10n.servicesSupervisorRoleBadge,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              if (data.phone.isNotEmpty || data.coverage.isNotEmpty) ...[
                const SizedBox(height: 10),
                if (data.phone.isNotEmpty)
                  ServicesAccountProfileDetail(
                    icon: Icons.phone_outlined,
                    text: data.phone,
                  ),
                if (data.coverage.isNotEmpty)
                  ServicesAccountProfileDetail(
                    icon: Icons.location_on_outlined,
                    text: data.coverage,
                  ),
              ],
              const SizedBox(height: 12),
              Text(
                l10n.servicesAccountLocalOnly,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: isSaving ? null : () => editProfile(l10n),
                icon: const MotionIcon(Icons.edit_outlined),
                label: Text(l10n.servicesAccountEditProfile),
              ),
            ],
          ),
        )),
        const SizedBox(height: 14),
        ScrollFx(child: ServicesAccountSectionCard(
          title: l10n.servicesAccountNotificationsTitle,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.servicesAccountAssignmentAlerts),
              value: data.assignmentAlerts,
              onChanged: isSaving
                  ? null
                  : (value) => updatePreference(
                        assignments: value,
                        complaints: data.complaintAlerts,
                        system: data.systemAlerts,
                      ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.servicesAccountComplaintAlerts),
              value: data.complaintAlerts,
              onChanged: isSaving
                  ? null
                  : (value) => updatePreference(
                        assignments: data.assignmentAlerts,
                        complaints: value,
                        system: data.systemAlerts,
                      ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.servicesAccountSystemAlerts),
              value: data.systemAlerts,
              onChanged: isSaving
                  ? null
                  : (value) => updatePreference(
                        assignments: data.assignmentAlerts,
                        complaints: data.complaintAlerts,
                        system: value,
                      ),
            ),
            Text(
              l10n.servicesAccountPreferencesLocalOnly,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        )),
        const SizedBox(height: 14),
        ScrollFx(child: ServicesAccountSectionCard(
          title: l10n.servicesAccountWalletTitle,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: MotionIcon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.ink,
              ),
              title: Text(l10n.servicesProfileOpenWallet),
              subtitle: Text(l10n.servicesProfileWalletDescription),
              trailing: const MotionIcon(Icons.chevron_right),
              onTap: () => Navigator.of(hostContext).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const ServicesSupervisorWalletScreen(
                    owner: SupervisorWalletOwner.services,
                  ),
                ),
              ),
            ),
          ],
        )),
        const SizedBox(height: 14),
        ScrollFx(child: ServicesAccountSectionCard(
          title: l10n.servicesAccountActivityTitle,
          children: [
            if (data.activity.isEmpty)
              Text(
                l10n.servicesAccountNoActivity,
                style: TextStyle(color: AppColors.textSecondary),
              )
            else
              for (final entry in data.activity.take(10))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const MotionIcon(Icons.history),
                  title: Text(servicesAccountActivityLabel(entry.action, l10n)),
                  subtitle: Text(
                    MaterialLocalizations.of(hostContext).formatFullDate(
                      entry.occurredAt.toLocal(),
                    ),
                  ),
                ),
            Text(
              l10n.servicesAccountActivityLocalOnly,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        )),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: isSaving ? null : () => confirmLogout(l10n),
          icon: const MotionIcon(Icons.logout),
          label: Text(l10n.logout),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: AppColors.cardBorder),
            minimumSize: const Size.fromHeight(48),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

String servicesAccountActivityLabel(String action, AppLocalizations l10n) =>
    switch (action) {
      'profileUpdated' => l10n.servicesAccountActivityProfileUpdated,
      'notificationPreferencesUpdated' =>
        l10n.servicesAccountActivityPreferencesUpdated,
      _ => l10n.servicesAccountActivityOther,
    };

class ServicesAccountProfileDetail extends StatelessWidget {
  final IconData icon;
  final String text;

  const ServicesAccountProfileDetail({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MotionIcon(icon, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(child: Text(text)),
          ],
        ),
      );
}

class ServicesAccountSectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const ServicesAccountSectionCard({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.cardBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      );
}
