import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_advertisement_local_store.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_supervisor_local_store.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/features/merchants/presentation/screens/ads_management_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_product_details_screen.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_supervisor_audit_event.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_details_advertisements_card.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_details_parts.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_suspension_sheet.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_details_summary_card.dart';

class MerchantDetailsScreen extends StatefulWidget {
  final MerchantEntity merchant;
  final bool? isLocallySuspended;

  const MerchantDetailsScreen({
    super.key,
    required this.merchant,
    this.isLocallySuspended,
  });

  @override
  State<MerchantDetailsScreen> createState() => _MerchantDetailsScreenState();
}

class _MerchantDetailsScreenState extends State<MerchantDetailsScreen> {
  /// The current commission value: a percentage or a fixed amount depending on
  /// [_commissionType].
  late double _commissionPercent;

  /// percent | fixed | default
  late String _commissionType;
  late bool _isSuspended;
  Map<String, MerchantAdvertisementStatus> _advertisementStatuses = {};
  List<MerchantSupervisorAuditEvent> _merchantAuditEvents = const [];

  MerchantEntity get merchant => widget.merchant;

  /// The merchant's server id (null = a local demo merchant).
  int? get _serverId => int.tryParse(merchant.id);

  @override
  void initState() {
    super.initState();
    _commissionType = merchant.commissionType;
    _commissionPercent = _commissionType == 'fixed'
        ? (merchant.commissionFixedAmount ?? 0)
        : (merchant.commissionPercent ?? merchant.defaultCommissionPercent ?? 0);
    _isSuspended = widget.isLocallySuspended ??
        (merchant.isSuspended ||
            merchant.status == MerchantStatus.temporarilySuspended);
    MerchantAdvertisementLocalStore.version.addListener(
      _refreshAdvertisementStatuses,
    );
    MerchantSupervisorLocalStore.revision.addListener(_refreshMerchantAudit);
    _refreshAdvertisementStatuses();
    _refreshCommission();
    _refreshMerchantAudit();
  }

  @override
  void dispose() {
    MerchantAdvertisementLocalStore.version.removeListener(
      _refreshAdvertisementStatuses,
    );
    MerchantSupervisorLocalStore.revision.removeListener(_refreshMerchantAudit);
    super.dispose();
  }

  Future<void> _refreshAdvertisementStatuses() async {
    try {
      final statuses = await MerchantAdvertisementLocalStore.loadStatuses();
      if (mounted) setState(() => _advertisementStatuses = statuses);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'merchant advertisement status refresh',
        ),
      );
      if (mounted) {
        _showMessage(AppLocalizations.of(context)!.adsLoadFailed);
      }
    }
  }

  Future<void> _refreshCommission() async {
    try {
      final overrides =
          await MerchantSupervisorLocalStore.getCommissionOverrides();
      final commission = overrides[merchant.id];
      if (mounted && commission != null) {
        setState(() {
          _commissionPercent = commission;
        });
      }
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'merchant commission refresh',
      ));
    }
  }

  Future<void> _refreshMerchantAudit() async {
    try {
      final events = await MerchantSupervisorLocalStore.getAuditEvents();
      final merchantNames = {merchant.name, merchant.nameEn};
      final matching = events.where((event) =>
          event.merchantId == merchant.id ||
          (event.merchantId == null && merchantNames.contains(event.subject)));
      if (mounted) setState(() => _merchantAuditEvents = matching.toList());
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'merchant investigation history',
      ));
    }
  }

  MerchantAdvertisementStatus _advertisementStatus(
    MerchantAdvertisement ad,
  ) =>
      _advertisementStatuses[ad.reference] ??
      MerchantAdvertisementLocalStore.statusFor(ad.reference, ad.status);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: MotionIcon(isArabic ? Icons.arrow_forward : Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          l10n.merchantInfoTitle,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Semantics(
              label: l10n.merchantInfoProfile,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.primaryDark,
                child: MotionIcon(
                  Icons.person_outline,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.cardBorder,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MotionIcon(Icons.circle, color: AppColors.success, size: 8),
                  const SizedBox(width: 6),
                  Text(
                    l10n.merchantInfoLiveMonitoring,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ScrollFx(child: MerchantDetailsSummaryCard(l10n: l10n, isArabic: isArabic, merchant: merchant, statusLabel: _statusLabel, isSuspended: _isSuspended, countAds: _countAds)),
          const SizedBox(height: 18),
          ScrollFx(child: MerchantDetailsActionButtons(l10n: l10n, serverId: _serverId, merchant: merchant, isSuspended: _isSuspended, liftMerchantSuspension: _liftMerchantSuspension, showSuspensionSheet: _showSuspensionSheet, hostContext: context)),
          const SizedBox(height: 18),
          ScrollFx(child: MerchantDetailsSettingsCard(l10n: l10n, merchant: merchant, commissionType: _commissionType, commissionLabel: _commissionLabel)),
          const SizedBox(height: 18),
          ScrollFx(child: MerchantDetailsBusinessInfoCard(l10n: l10n, isArabic: isArabic, merchant: merchant)),
          const SizedBox(height: 18),
          ScrollFx(child: MerchantDetailsAdvertisementsCard(l10n: l10n, isArabic: isArabic, merchant: merchant, openProducts: _openProducts, openProduct: _openProduct, advertisementStatus: _advertisementStatus)),
          const SizedBox(height: 18),
          ScrollFx(child: MerchantDetailsInvestigationHistoryCard(l10n: l10n, isArabic: isArabic, merchantAuditEvents: _merchantAuditEvents)),
        ],
      ),
    );
  }

  Future<void> _showSuspensionSheet() async {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final result =
        await showModalBottomSheet<({String reason, String details, int? days})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MerchantSuspensionSheet(merchant: merchant),
    );
    if (result == null || !mounted) return;
    try {
      // The reason the supervisor wrote reaches the merchant, together with the
      // suspension type (until corrected / 7 days / legal).
      await MerchantSupervisorLocalStore.setMerchantSuspended(
        merchantId: merchant.id,
        merchantName: merchant.getName(isArabic),
        isSuspended: true,
        action: result.details.isEmpty ? 'مخالفة لسياسة المنصة' : result.details,
        details: result.reason,
        days: result.days,
      );
      if (!mounted) return;
      setState(() => _isSuspended = true);
      AppSnackBar.showSuccess(context, l10n.merchantSuspendSuccess);
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'merchant suspension',
        ),
      );
      if (mounted) {
        AppSnackBar.showError(
          context,
          _serverId != null ? MerchantsApi.messageOf(error) : l10n.merchantSuspensionSaveError,
        );
      }
    }
  }

  Future<void> _liftMerchantSuspension() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.merchantUnsuspendAction),
        content: Text(l10n.merchantUnsuspendConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.merchantUnsuspendAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await MerchantSupervisorLocalStore.setMerchantSuspended(
        merchantId: merchant.id,
        merchantName: merchant.getName(l10n.localeName.startsWith('ar')),
        isSuspended: false,
        action: l10n.merchantAuditUnsuspended,
        details: l10n.merchantUnsuspendSuccess,
      );
      if (!mounted) return;
      setState(() => _isSuspended = false);
      AppSnackBar.showSuccess(context, l10n.merchantUnsuspendSuccess);
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'merchant suspension',
        ),
      );
      if (mounted) {
        AppSnackBar.showError(
          context,
          _serverId != null ? MerchantsApi.messageOf(error) : l10n.merchantSuspensionSaveError,
        );
      }
    }
  }

  /// The current commission in words: percentage / fixed amount / general rate.
  String get _commissionLabel => switch (_commissionType) {
        'fixed' => 'مبلغ ثابت ${merchantDetailsNum(_commissionPercent)} ج.م على كل طلب',
        'percent' => 'نسبة ${merchantDetailsNum(_commissionPercent)}% من كل طلب',
        _ => 'النسبة العامة للمنصة ${merchantDetailsNum(merchant.defaultCommissionPercent ?? _commissionPercent)}%',
      };

  /// All of the merchant's products (real, from the server) with approve,
  /// reject and suspend.
  void _openProducts(AppLocalizations l10n, bool isArabic) {
    final id = _serverId;
    if (id == null) {
      _showAllAdvertisements(l10n, isArabic);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AdsManagementScreen(merchantId: id, merchantName: merchant.name),
    ));
  }

  void _openProduct(MerchantAdvertisement ad) {
    final id = int.tryParse(ad.reference.replaceFirst('P-', ''));
    if (id == null || _serverId == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MerchantProductDetailsScreen(id: id),
    ));
  }

  String _countAds(MerchantAdvertisementStatus status) =>
      merchant.recentAdvertisements
          .where((ad) {
            final current = _advertisementStatus(ad);
            return current == status ||
                (status == MerchantAdvertisementStatus.underReview &&
                    (current == MerchantAdvertisementStatus.awaitingFinance ||
                        current ==
                            MerchantAdvertisementStatus.awaitingManagement));
          })
          .length
          .toString();

  String _statusLabel(AppLocalizations l10n) {
    if (_isSuspended) {
      return l10n.merchantInfoStatusSuspended;
    }
    return switch (merchant.status) {
      MerchantStatus.active => l10n.merchantInfoStatusActive,
      MerchantStatus.activeVerified => l10n.merchantInfoStatusActiveVerified,
      MerchantStatus.underAudit => l10n.merchantInfoStatusUnderAudit,
      MerchantStatus.updateRequired => l10n.merchantInfoStatusUpdateRequired,
      MerchantStatus.temporarilySuspended => l10n.merchantInfoStatusSuspended,
    };
  }

  void _showAllAdvertisements(AppLocalizations l10n, bool isArabic) {
    final advertisements = merchant.allAdvertisements.isEmpty
        ? merchant.recentAdvertisements
        : merchant.allAdvertisements;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78,
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.textMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.merchantInfoShowAll(advertisements.length.toString()),
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: advertisements.isEmpty
                    ? Center(child: Text(l10n.merchantInfoNoAds))
                    : ListView(
                        shrinkWrap: true,
                        children: advertisements
                            .map(
                              (ad) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(ad.getTitle(isArabic)),
                                subtitle: Text(
                                  '${ad.reference} • ${ad.price} '
                                  '${l10n.finRequestCurrency}',
                                ),
                                trailing: merchantDetailsBadge(
                                  merchantDetailsAdvertisementStatusLabel(
                                    l10n,
                                    _advertisementStatus(ad),
                                  ),
                                  merchantDetailsAdvertisementStatusBackground(
                                    _advertisementStatus(ad),
                                  ),
                                  merchantDetailsAdvertisementStatusForeground(
                                    _advertisementStatus(ad),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    AppSnackBar.showInfo(context, message);
  }
}
