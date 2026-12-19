import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_supervisor_local_store.dart';
import 'package:barwah_app/features/merchants/presentation/controllers/merchants_cubit.dart';
import 'package:barwah_app/features/merchants/presentation/controllers/merchants_state.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_details_screen.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_card.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_search_filter_bar.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervisor_app_bar.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervisor_header_card.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_server_escalations_button.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_location_requests_button.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_store_name_requests_button.dart';

class MerchantsDashboardScreen extends StatefulWidget {
  final bool showAppBar;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onLinkNewMerchant;

  const MerchantsDashboardScreen({
    super.key,
    this.showAppBar = true,
    this.onNotificationTap,
    this.onProfileTap,
    this.onLinkNewMerchant,
  });

  @override
  State<MerchantsDashboardScreen> createState() =>
      _MerchantsDashboardScreenState();
}

class _MerchantsDashboardScreenState extends State<MerchantsDashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  Map<String, bool> _suspensionOverrides = const {};

  @override
  void initState() {
    super.initState();
    MerchantSupervisorLocalStore.revision.addListener(_loadSuspensionOverrides);
    _loadSuspensionOverrides();
  }

  @override
  void dispose() {
    MerchantSupervisorLocalStore.revision
        .removeListener(_loadSuspensionOverrides);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSuspensionOverrides() async {
    try {
      final overrides =
          await MerchantSupervisorLocalStore.getSuspensionOverrides();
      if (mounted) setState(() => _suspensionOverrides = overrides);
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'merchant suspension status refresh',
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: widget.showAppBar
          ? SupervisorAppBar(
              onNotificationTap: widget.onNotificationTap,
              onProfileTap: widget.onProfileTap,
            )
          : null,
      body: BlocBuilder<MerchantsCubit, MerchantsState>(
        builder: (context, state) {
          if (state is MerchantsLoading || state is MerchantsInitial) {
            return Center(
              child: CircularProgressIndicator(
                color: AppColors.ink,
              ),
            );
          }

          if (state is MerchantsError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    MotionIcon(Icons.error_outline,
                        color: AppColors.danger, size: 48),
                    const SizedBox(height: 12),
                    Text(state.message, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () =>
                          context.read<MerchantsCubit>().loadMerchants(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                      ),
                      child: const Text('إعادة المحاولة',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
            );
          }

          final loadedState = state as MerchantsLoaded;

          return BrandRefreshIndicator(
            onRefresh: () => context.read<MerchantsCubit>().refresh(),
            child: ListView(
                  padding: EdgeInsets.fromLTRB(
                      16, 12, 16, 90 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    // 1. Supervisor Welcome & Stats Header Card
                    ScrollFx(child: SupervisorHeaderCard(stats: loadedState.stats)),

                    if (AuthSession.isSignedIn) ...[
                      const SizedBox(height: 12),
                      // 1.1 Escalations to the executive manager (from the
                      // server).
                      const ScrollFx(child: MerchantServerEscalationsButton()),
                      const SizedBox(height: 12),
                      // 1.2 التاجر بيطلب يغيّر مكان/عنوان محله والمشرف يوافق أو يرفض.
                      const ScrollFx(child: MerchantLocationRequestsButton()),
                      const SizedBox(height: 12),
                      // 1.3 التاجر بيطلب يغيّر اسم متجره والمشرف يوافق أو يرفض.
                      const ScrollFx(child: MerchantStoreNameRequestsButton()),
                    ],

                    const SizedBox(height: 16),

                    // 2. Search & Category Filters Bar
                    ScrollFx(child: MerchantSearchFilterBar(
                      searchController: _searchController,
                      stats: loadedState.stats,
                      selectedFilterIndex: loadedState.selectedFilterIndex,
                      onSearchChanged: (query) =>
                          context.read<MerchantsCubit>().searchMerchants(query),
                      onClearSearch: () {
                        _searchController.clear();
                        context.read<MerchantsCubit>().searchMerchants('');
                      },
                      onFilterSelected: (index) =>
                          context.read<MerchantsCubit>().setFilterIndex(index),
                    )),

                    const SizedBox(height: 16),

                    // 3. Section Header: [Stores Under Supervision] [5 of 18]
                    ScrollFx(child: Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        // Section Title & Badge
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.cardBorder,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  l10n.storesRatio(
                                    loadedState.filteredMerchants.length
                                        .toString(),
                                    loadedState.allMerchants.length.toString(),
                                  ),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  l10n.registeredStoresSection,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )),

                    const SizedBox(height: 12),

                    // 4. Merchants List
                    if (loadedState.filteredMerchants.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(40.0),
                        child: Center(
                          child: Column(
                            children: [
                              MotionIcon(Icons.storefront_outlined,
                                  size: 48, color: AppColors.textMuted),
                              const SizedBox(height: 12),
                              Text(
                                l10n.noMerchantsFound,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...loadedState.filteredMerchants.map(
                        (merchant) => MerchantCard(
                          merchant: merchant,
                          isLocallySuspended: _suspensionOverrides[merchant.id],
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => MerchantDetailsScreen(
                                  merchant: merchant,
                                  isLocallySuspended:
                                      _suspensionOverrides[merchant.id],
                                ),
                              ),
                            );
                          },
                          onActionTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    MerchantDetailsScreen(merchant: merchant),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
          );
        },
      ),
    );
  }
}
