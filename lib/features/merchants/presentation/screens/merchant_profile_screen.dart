import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/localization/app_locale_controller.dart';
import 'package:barwah_app/core/theme/app_theme_switcher.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_supervisor_local_store.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_supervisor_audit_event.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_complaints_entry.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_parts.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_supervisor_account_screen.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_profile/merchant_profile_audit_history.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_profile/merchant_profile_authorization_card.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_profile/merchant_profile_parts.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_profile/merchant_profile_profile_summary.dart';

class MerchantProfileScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final VoidCallback? onSupervisedMerchantsTap;

  const MerchantProfileScreen({
    super.key,
    required this.onLogout,
    this.onSupervisedMerchantsTap,
  });

  @override
  State<MerchantProfileScreen> createState() => _MerchantProfileScreenState();
}

class _MerchantProfileScreenState extends State<MerchantProfileScreen> {

  MerchantProfileMerchantProfileData _data = const MerchantProfileMerchantProfileData();
  List<MerchantSupervisorAuditEvent> _auditEvents = const [];
  bool _isLoading = true;
  bool _isSaving = false;
  Object? _loadError;
  Object? _auditError;

  @override
  void initState() {
    super.initState();
    MerchantSupervisorLocalStore.revision.addListener(_onAuditChanged);
    _load();
    _loadAudit();
  }

  @override
  void dispose() {
    MerchantSupervisorLocalStore.revision.removeListener(_onAuditChanged);
    super.dispose();
  }

  void _onAuditChanged() {
    _loadAudit();
  }

  Future<void> _loadAudit() async {
    try {
      final events = await MerchantSupervisorLocalStore.getAuditEvents();
      if (!mounted) return;
      setState(() {
        _auditEvents = events;
        _auditError = null;
      });
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'merchant supervisor audit',
        ),
      );
      if (mounted) setState(() => _auditError = error);
    }
  }

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(merchantProfileStorageKey);
      final loaded = encoded == null
          ? const MerchantProfileMerchantProfileData()
          : MerchantProfileMerchantProfileData.fromJson(
              jsonDecode(encoded) as Map<String, dynamic>,
            );
      if (!mounted) return;
      setState(() {
        _data = loaded;
        _isLoading = false;
        _loadError = null;
      });
    } on Object catch (error) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          library: 'merchant profile',
          context: ErrorDescription('while loading local profile preferences'),
        ),
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error;
      });
    }
  }

  Future<void> _updatePreference({
    required String setting,
    required bool value,
  }) async {
    if (_isLoading || _isSaving || _loadError != null) return;

    setState(() => _isSaving = true);
    final next = _data.withPreferenceChange(
      setting: setting,
      value: value,
      occurredAt: DateTime.now(),
    );
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        merchantProfileStorageKey,
        jsonEncode(next.toJson()),
      );
      if (!saved) {
        throw StateError('Could not save merchant profile preferences.');
      }
      if (!mounted) return;
      setState(() {
        _data = next;
        _isSaving = false;
      });
      await _loadAudit();
    } on Object catch (error) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          library: 'merchant profile',
          context: ErrorDescription('while saving a local profile preference'),
        ),
      );
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.merchantProfileSaveError),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Real account: all data comes from the server. This page is for demo mode
    // only.
    if (AuthSession.isSignedIn) {
      return MerchantSupervisorAccountScreen(onLogout: widget.onLogout);
    }
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          children: [
            ScrollFx(child: MerchantProfileProfileSummary(l10n: l10n, onSupervisedMerchantsTap: widget.onSupervisedMerchantsTap)),
            const SizedBox(height: 16),
            ScrollFx(child: merchantProfileSectionHeading(
              l10n.merchantProfileDocumentsTitle,
              Icons.circle,
              AppColors.primaryDark,
            )),
            const SizedBox(height: 8),
            ScrollFx(child: MerchantProfileAuthorizationCard(l10n: l10n, showDocumentDetails: _showDocumentDetails)),
            const SizedBox(height: 8),
            ScrollFx(child: MerchantProfileDocumentTile(l10n: l10n, icon: Icons.menu_book_outlined, title: l10n.merchantProfileGovernanceGuide, subtitle: l10n.merchantProfileGuideSubtitle, trailing: '2025', id: 'GUIDE-2025', showDocumentDetails: _showDocumentDetails)),
            const SizedBox(height: 8),
            ScrollFx(child: MerchantProfileDocumentTile(l10n: l10n, icon: Icons.gavel_outlined, title: l10n.merchantProfileDelegationDocument, subtitle: l10n.merchantProfileDelegationSubtitle, id: 'DEL-SUP-4092', showDocumentDetails: _showDocumentDetails)),
            const SizedBox(height: 18),
            ScrollFx(child: merchantProfileSectionHeading(
              l10n.merchantProfileFieldPermissions,
              Icons.circle,
              AppColors.info,
              trailing: l10n.merchantProfileUpdatedAutomatically,
            )),
            const SizedBox(height: 8),
            ScrollFx(child: MerchantProfilePreferences(l10n: l10n, data: _data, isLoading: _isLoading, isSaving: _isSaving, loadError: _loadError, updatePreference: _updatePreference, load: _load)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('merchant_profile_change_settings'),
              onPressed: () => _showSettingsSheet(l10n),
              icon: const MotionIcon(Icons.tune_outlined, size: 18),
              label: Text(l10n.merchantProfileChangeSettings),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                backgroundColor: AppColors.surface,
                side: BorderSide(color: AppColors.cardBorder),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ScrollFx(child: Card(
              color: AppColors.surface,
              child: ListTile(
                leading: MotionIcon(Icons.language, color: AppColors.info),
                title: Text(l10n.switchLanguage),
                trailing: const MotionIcon(Icons.chevron_right),
                onTap: AppLocaleController.instance.toggle,
              ),
            )),
            const SizedBox(height: 8),
            ScrollFx(child: Card(
              color: AppColors.surface,
              child: ListTile(
                leading: MotionIcon(Icons.brightness_6_outlined, color: AppColors.info),
                title: Text(l10n.localeName.startsWith('ar') ? 'المظهر' : 'Appearance'),
                trailing: const MotionIcon(Icons.chevron_right),
                onTap: () => showAppThemeSheet(context),
              ),
            )),
            ScrollFx(child: Padding(
              padding: const EdgeInsetsDirectional.only(top: 7),
              child: Text(
                l10n.merchantProfileLocalOnlyNotice,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            )),
            const SizedBox(height: 18),
            ScrollFx(child: merchantProfileSectionHeading(
              l10n.merchantProfileSecurityAudit,
              Icons.circle,
              AppColors.textMuted,
              trailing: l10n.merchantProfileViewAll,
            )),
            ScrollFx(child: Padding(
              padding: const EdgeInsetsDirectional.only(top: 6),
              child: Text(
                l10n.merchantProfileLocalAuditNotice,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            )),
            const SizedBox(height: 8),
            ScrollFx(child: MerchantProfileAuditHistory(l10n: l10n, auditEvents: _auditEvents, auditError: _auditError, data: _data, showAllAuditEvents: _showAllAuditEvents)),
            const SizedBox(height: 18),
            ScrollFx(child: const MerchantComplaintsEntry()),
            const SizedBox(height: 18),
            ScrollFx(child: merchantProfileSectionHeading(
              l10n.merchantProfileFinancialWallet,
              Icons.account_balance_wallet_outlined,
              AppColors.info,
              trailing: l10n.merchantProfileJustUpdated,
            )),
            const SizedBox(height: 8),
            ScrollFx(child: MerchantProfileWalletCard(l10n: l10n, openWallet: _openWallet)),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _confirmLogout,
                icon: const MotionIcon(Icons.logout, size: 18),
                label: Text(l10n.logout),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(color: AppColors.cardBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmMessage),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.logoutCancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.logoutConfirm)),
        ],
      ),
    );
    if (confirmed == true && mounted) widget.onLogout();
  }

  Future<void> _showSettingsSheet(AppLocalizations l10n) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        height: MediaQuery.sizeOf(sheetContext).height * .78,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.cardBorder,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                MotionIcon(Icons.tune_outlined, color: AppColors.ink),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.merchantProfileChangeSettings,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  tooltip:
                      MaterialLocalizations.of(sheetContext).closeButtonTooltip,
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  icon: const MotionIcon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  ScrollFx(child: MerchantProfilePreferences(l10n: l10n, data: _data, isLoading: _isLoading, isSaving: _isSaving, loadError: _loadError, updatePreference: _updatePreference, load: _load)),
                  const SizedBox(height: 8),
                  ScrollFx(child: Card(
                    color: AppColors.surface,
                    child: ListTile(
                      leading:
                          MotionIcon(Icons.language, color: AppColors.info),
                      title: Text(l10n.switchLanguage),
                      trailing: const MotionIcon(Icons.chevron_right),
                      onTap: AppLocaleController.instance.toggle,
                    ),
                  )),
                  const SizedBox(height: 8),
                  ScrollFx(child: Card(
                    color: AppColors.surface,
                    child: ListTile(
                      leading: MotionIcon(Icons.brightness_6_outlined, color: AppColors.info),
                      title: Text(l10n.localeName.startsWith('ar') ? 'المظهر' : 'Appearance'),
                      trailing: const MotionIcon(Icons.chevron_right),
                      onTap: () => showAppThemeSheet(context),
                    ),
                  )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAllAuditEvents(AppLocalizations l10n) async {
    final isArabic = l10n.localeName.startsWith('ar');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.94,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'كل العمليات الرقابية'
                            : 'All supervisory activity',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const MotionIcon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _auditEvents.isEmpty
                    ? Center(
                        child: Text(isArabic
                            ? 'لا توجد عمليات رقابية مسجلة.'
                            : 'No supervisory activity recorded.'),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: _auditEvents.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: AppColors.surfaceHighlight),
                        itemBuilder: scrollFxItems((context, index) {
                          final activity = _auditEvents[index];
                          return merchantProfileActivity(
                            icon: Icons.fact_check_outlined,
                            title: activity.action,
                            subtitle: [
                              activity.subject,
                              if (activity.details.isNotEmpty) activity.details,
                            ].join(' · '),
                            time: intl.DateFormat.yMd(l10n.localeName)
                                .add_jm()
                                .format(activity.occurredAt),
                          );
                        }),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDocumentDetails(
    AppLocalizations l10n,
    String documentId,
  ) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.merchantProfileDocumentDetails),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.merchantProfileName),
            const SizedBox(height: 8),
            Text('${l10n.merchantProfileDocumentNumber}: $documentId'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.merchantProfileClose),
          ),
        ],
      ),
    );
  }

  void _openWallet() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const ServicesSupervisorWalletScreen(
          owner: SupervisorWalletOwner.merchant,
        ),
      ),
    );
  }
}
