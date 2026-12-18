import 'package:flutter/material.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_supervisor_local_store.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/features/merchants/presentation/controllers/merchants_cubit.dart';
import 'package:barwah_app/features/merchants/presentation/controllers/merchants_state.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervised_merchants/supervised_merchants_field_accounts_overview_card.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervised_merchants/supervised_merchants_merchant_card.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervised_merchants/supervised_merchants_parts.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervised_merchants/supervised_merchants_remaining_stores_card.dart';

class SupervisedMerchantsScreen extends StatelessWidget {
  const SupervisedMerchantsScreen({super.key, this.focusId});

  /// The merchant a notification pointed at: it comes first, outlined.
  final int? focusId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<MerchantsCubit>()..loadSupervisedMerchants(),
      child: _SupervisedMerchantsContent(focusId: focusId),
    );
  }
}

class _SupervisedMerchantsContent extends StatefulWidget {
  const _SupervisedMerchantsContent({this.focusId});

  final int? focusId;

  @override
  State<_SupervisedMerchantsContent> createState() =>
      _SupervisedMerchantsContentState();
}

class _SupervisedMerchantsContentState
    extends State<_SupervisedMerchantsContent> {
  final TextEditingController _searchController = TextEditingController();
  bool _showAllRemaining = false;
  int _selectedChipIndex = 0;
  Map<String, bool> _suspensionOverrides = const {};

  @override
  void initState() {
    super.initState();
    MerchantSupervisorLocalStore.revision.addListener(_onSuspensionChanged);
    _loadSuspensionOverrides();
  }

  @override
  void dispose() {
    MerchantSupervisorLocalStore.revision.removeListener(_onSuspensionChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSuspensionChanged() {
    _loadSuspensionOverrides();
  }

  Future<void> _loadSuspensionOverrides() async {
    try {
      final overrides =
          await MerchantSupervisorLocalStore.getSuspensionOverrides();
      if (mounted) setState(() => _suspensionOverrides = overrides);
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'merchant suspension status',
        ),
      );
    }
  }

  bool _isSuspended(MerchantEntity merchant) =>
      _suspensionOverrides[merchant.id] ??
      (merchant.isSuspended ||
          merchant.status == MerchantStatus.temporarilySuspended);

  void _onChipSelected(int index, MerchantsCubit cubit) {
    setState(() {
      _selectedChipIndex = index;
    });

    MerchantStatus? status;
    if (index == 1) {
      status = MerchantStatus.activeVerified;
    } else if (index == 2) {
      status = MerchantStatus.underAudit;
    }

    cubit.setFilterStatus(status, index);
  }

  void _showAddMerchantSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final nameController = TextEditingController();
    final crController = TextEditingController();
    final phoneController = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryDark.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: MotionIcon(
                      Icons.storefront_outlined,
                      color: AppColors.ink,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.addNewMerchantToSupervision,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.supervisedAreaLabel,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: l10n.merchantNameField,
                  hintText: 'مثال: شركة الرواد للتجارة',
                  prefixIcon: const MotionIcon(Icons.business_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: crController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.merchantCrField,
                  hintText: '1010XXXXXX',
                  prefixIcon: const MotionIcon(Icons.badge_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: l10n.merchantPhoneField,
                  hintText: '+966 5X XXX XXXX',
                  prefixIcon: const MotionIcon(Icons.phone_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  AppSnackBar.showSuccess(
                    context,
                    'تم إرسال طلب ضم التاجر لنطاق إشرافك بنجاح',
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  l10n.addNewMerchantToSupervision,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cubit = context.read<MerchantsCubit>();

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: _buildCustomAppBar(context, l10n),
      body: BlocBuilder<MerchantsCubit, MerchantsState>(
        builder: (context, state) {
          if (state is MerchantsLoading) {
            return Center(
              child: CircularProgressIndicator(color: AppColors.ink),
            );
          }

          if (state is MerchantsError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  MotionIcon(Icons.error_outline,
                      color: AppColors.dangerDark, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    state.message,
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => cubit.loadMerchants(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(l10n.retryLoadMerchants),
                  ),
                ],
              ),
            );
          }

          if (state is! MerchantsLoaded) {
            return const SizedBox.shrink();
          }

          final stats = state.stats;
          final isSuspendedFilter = _selectedChipIndex == 3;
          final merchants = focusFirst(
              state.filteredMerchants
                  .where((merchant) => isSuspendedFilter
                      ? _isSuspended(merchant)
                      : _suspensionOverrides[merchant.id] != true)
                  .toList(growable: false),
              widget.focusId,
              (merchant) => int.tryParse(merchant.id));

          final isAllFilterActive =
              _selectedChipIndex == 0 && _searchController.text.trim().isEmpty;
          final displayedMerchants =
              (isAllFilterActive && !_showAllRemaining && merchants.length > 5)
                  ? merchants.sublist(0, 5)
                  : merchants;

          return Stack(
            children: [
              // 1. The scrollable list takes the full space
              Positioned.fill(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom:
                        90, // bottom spacing so content isn't hidden behind the button
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top Supervision Scope Strip
                      ScrollFx(child: SupervisedMerchantsSupervisionScopeStrip(stats: stats, l10n: l10n)),
                      const SizedBox(height: 14),

                      // Field Accounts Overview Card
                      SupervisedMerchantsFieldAccountsOverviewCard(stats: stats, l10n: l10n),
                      const SizedBox(height: 16),

                      // Search Bar
                      ScrollFx(child: _buildSearchBar(context, cubit, l10n)),
                      const SizedBox(height: 12),

                      // Filter Chips Row
                      ScrollFx(child: SupervisedMerchantsFilterChipsRow(stats: stats, cubit: cubit, l10n: l10n, suspendedCount: state.allMerchants.where(_isSuspended).length, selectedChipIndex: _selectedChipIndex, onChipSelected: _onChipSelected)),
                      const SizedBox(height: 14),
                      if (isSuspendedFilter) ...[
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            l10n.merchantSuspendedSection,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      // Sort & Result Count Header
                      ScrollFx(child: SupervisedMerchantsSortHeader(count: merchants.length, l10n: l10n)),
                      const SizedBox(height: 10),

                      // Merchants List
                      if (merchants.isEmpty)
                        SupervisedMerchantsEmptyState(l10n: l10n)
                      else ...[
                        for (final merchant in displayedMerchants)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: NoticeFocusOutline(
                              radius: 16,
                              focused: widget.focusId != null && int.tryParse(merchant.id) == widget.focusId,
                              child: SupervisedMerchantsMerchantCard(merchant: merchant, l10n: l10n, isSuspended: _isSuspended(merchant), suspensionOverrides: _suspensionOverrides, hostContext: context),
                            ),
                          ),
                        if (isAllFilterActive && !_showAllRemaining)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: SupervisedMerchantsRemainingStoresCard(remainingCount: 13, l10n: l10n, onToggle: () {
                                setState(() {
                                  _showAllRemaining = true;
                                });
                              }),
                          ),
                      ],

                    ],
                  ),
                ),
              ),

              // 2. The floating button pinned at the bottom of the screen
              // without a background
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: SupervisedMerchantsStickyBottomButton(l10n: l10n, showAddMerchantSheet: _showAddMerchantSheet, hostContext: context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  PreferredSizeWidget _buildCustomAppBar(
      BuildContext context, AppLocalizations l10n) {
    return AppBar(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.ink,
      elevation: 0,
      centerTitle: false,
      leading: IconButton(
        icon: MotionIcon(Icons.arrow_back,
            color: AppColors.ink, size: 22),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  l10n.supervisedMerchantsBadge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            l10n.merchantsUnderSupervisionTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon:
              MotionIcon(Icons.search, color: AppColors.ink, size: 22),
          onPressed: () {},
        ),
      ],
    );
  }

  Widget _buildSearchBar(
      BuildContext context, MerchantsCubit cubit, AppLocalizations l10n) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) {
          cubit.searchMerchants(val);
          setState(() {});
        },
        decoration: InputDecoration(
          hintText: l10n.searchMerchantPlaceholder,
          hintStyle: TextStyle(
            color: AppColors.textMuted,
            fontSize: 13,
          ),
          prefixIcon: MotionIcon(
            Icons.search,
            color: AppColors.textSecondary,
            size: 20,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const MotionIcon(Icons.clear, size: 18),
                  color: AppColors.textSecondary,
                  onPressed: () {
                    _searchController.clear();
                    cubit.searchMerchants('');
                    setState(() {});
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildFieldGovernanceCard(
      BuildContext context, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: AppColors.blueFill,
              border: AppColors.blueEdge,
              boxShadow: AppColors.blueGlow,
              color: AppColors.primaryDark,
              borderRadius: BorderRadius.circular(10),
            ),
            child: MotionIcon(
              Icons.shield,
              color: AppColors.info,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.fieldGovernanceCardTitle,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.fieldGovernanceCardBody,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
