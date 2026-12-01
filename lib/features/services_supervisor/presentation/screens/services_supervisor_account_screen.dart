import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_account/services_account_account.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_account/services_account_parts.dart';

class ServicesSupervisorAccountScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const ServicesSupervisorAccountScreen({super.key, required this.onLogout});

  @override
  State<ServicesSupervisorAccountScreen> createState() =>
      _ServicesSupervisorAccountScreenState();
}

class _ServicesSupervisorAccountScreenState
    extends State<ServicesSupervisorAccountScreen> {

  ServicesAccountAccountData _data = const ServicesAccountAccountData();
  bool _isLoading = true;
  bool _isSaving = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(servicesAccountStorageKey);
      final loaded = encoded == null
          ? const ServicesAccountAccountData()
          : ServicesAccountAccountData.fromJson(
              jsonDecode(encoded) as Map<String, dynamic>,
            );
      if (!mounted) return;
      final shown = loaded.name.isEmpty && AuthSession.name.isNotEmpty
          ? loaded.copyWith(name: AuthSession.name)
          : loaded;
      setState(() {
        _data = shown;
        _isLoading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  Future<void> _save(ServicesAccountAccountData next, String action) async {
    setState(() => _isSaving = true);
    final updated = next.copyWith(
      activity: [
        ServicesAccountAccountActivity(action: action, occurredAt: DateTime.now()),
        ...next.activity,
      ].take(100).toList(growable: false),
    );
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        servicesAccountStorageKey,
        jsonEncode(updated.toJson()),
      );
      if (!saved) {
        throw StateError('Could not save services supervisor account data.');
      }
      if (!mounted) return;
      setState(() {
        _data = updated;
        _isSaving = false;
      });
      _showMessage(AppLocalizations.of(context)!.servicesAccountSaved);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage(
        AppLocalizations.of(context)!.servicesAccountSaveError('$error'),
      );
    }
  }

  Future<void> _editProfile(AppLocalizations l10n) async {
    final nameController = TextEditingController(text: _data.name);
    final phoneController = TextEditingController(text: _data.phone);
    final coverageController = TextEditingController(text: _data.coverage);
    try {
      final result = await showDialog<ServicesAccountProfileFormValue>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.servicesAccountEditProfile),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: l10n.servicesAccountName,
                  ),
                ),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: l10n.servicesAccountPhone,
                  ),
                ),
                TextField(
                  controller: coverageController,
                  decoration: InputDecoration(
                    labelText: l10n.servicesAccountCoverage,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.servicesAccountLocalOnly,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.logoutCancel),
            ),
            FilledButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  _showMessage(l10n.servicesAccountNameRequired);
                  return;
                }
                Navigator.of(dialogContext).pop(
                  ServicesAccountProfileFormValue(
                    name: name,
                    phone: phoneController.text.trim(),
                    coverage: coverageController.text.trim(),
                  ),
                );
              },
              child: Text(l10n.servicesAccountSave),
            ),
          ],
        ),
      );
      if (result == null || !mounted) return;
      await _save(
        _data.copyWith(
          name: result.name,
          phone: result.phone,
          coverage: result.coverage,
        ),
        'profileUpdated',
      );
    } finally {
      nameController.dispose();
      phoneController.dispose();
      coverageController.dispose();
    }
  }

  Future<void> _updatePreference({
    required bool assignments,
    required bool complaints,
    required bool system,
  }) =>
      _save(
        _data.copyWith(
          assignmentAlerts: assignments,
          complaintAlerts: complaints,
          systemAlerts: system,
        ),
        'notificationPreferencesUpdated',
      );

  Future<void> _confirmLogout(AppLocalizations l10n) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.servicesAccountLogoutTitle),
        content: Text(l10n.servicesAccountLogoutMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.logoutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.logout),
          ),
        ],
      ),
    );
    if (shouldLogout == true) widget.onLogout();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? ServicesAccountLoadError(l10n: l10n, load: _load)
              : ServicesAccountAccount(l10n: l10n, data: _data, isSaving: _isSaving, editProfile: _editProfile, updatePreference: _updatePreference, confirmLogout: _confirmLogout, hostContext: context),
    );
  }

}
