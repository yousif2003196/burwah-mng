import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_provider_api_data_source.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/service_provider_catalog.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_provider_state_store.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_provider.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_misc.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/service_provider_profile_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_providers/service_provider_card.dart';

class ServicesProvidersScreen extends StatefulWidget {
  const ServicesProvidersScreen({super.key});

  @override
  State<ServicesProvidersScreen> createState() =>
      _ServicesProvidersScreenState();
}

class _ServicesProvidersScreenState extends State<ServicesProvidersScreen> {
  final TextEditingController _searchController = TextEditingController();
  ServiceProviderCategory? _selectedCategory;
  Map<String, ServicesProviderState> _states = const {};

  @override
  void initState() {
    super.initState();
    _loadStates();
    ServicesProviderStateStore.revision.addListener(_loadStates);
    if (AuthSession.isSignedIn) {
      serviceProviders.clear();
      ServicesProviderApiDataSource.refreshCatalog().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _loadStates() async {
    try {
      final states = await ServicesProviderStateStore().load();
      if (mounted) setState(() => _states = states);
    } on Object catch (error) {
      debugPrint('Provider states unavailable: $error');
    }
  }

  ServiceProvider _effective(ServiceProvider p) =>
      applyProviderState(p, _states[p.id]);

  @override
  void dispose() {
    ServicesProviderStateStore.revision.removeListener(_loadStates);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final query = _searchController.text.trim().toLowerCase();
    final visibleProviders = serviceProviders.map(_effective).where((provider) {
      final searchableText = [
        provider.nameAr,
        provider.nameEn,
        provider.tradeAr,
        provider.tradeEn,
        provider.cityAr,
        provider.cityEn,
      ].join(' ').toLowerCase();
      return (_selectedCategory == null ||
              provider.category == _selectedCategory) &&
          (query.isEmpty || searchableText.contains(query));
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        ScrollFx(child: _buildHeader(l10n)),
        const SizedBox(height: 14),
        if (AuthSession.isSignedIn) ...[
          ScrollFx(
            child: ProviderApplicationsEntry(
              // Approving a new provider adds them to the list.
              onChanged: () => ServicesProviderApiDataSource.refreshCatalog().then((_) {
                if (mounted) setState(() {});
              }),
            ),
          ),
          const SizedBox(height: 14),
        ],
        ScrollFx(child: _buildSummary(l10n)),
        const SizedBox(height: 14),
        ScrollFx(child: _buildSearch(l10n)),
        const SizedBox(height: 10),
        ScrollFx(child: _buildCategoryFilters(l10n)),
        const SizedBox(height: 14),
        if (visibleProviders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(
              l10n.servicesProvidersEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final provider in visibleProviders) ...[
            ServiceProviderCard(
              provider: provider,
              isArabic: isArabic,
              onTap: () => _openProviderDetails(context, provider, isArabic),
            ),
            const SizedBox(height: 12),
          ],
        const SizedBox(height: 4),
        ScrollFx(child: _buildGovernanceNote(l10n)),
      ],
    );
  }

  Widget _buildSearch(AppLocalizations l10n) {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: l10n.servicesProvidersSearchHint,
        prefixIcon: MotionIcon(Icons.search, color: AppColors.textSecondary),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.servicesProvidersClearSearch,
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const MotionIcon(Icons.close),
              ),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.info),
        ),
      ),
    );
  }

  Widget _buildCategoryFilters(AppLocalizations l10n) {
    final categories = <({String label, ServiceProviderCategory? category})>[
      (label: l10n.servicesFilterAll, category: null),
      (
        label: l10n.servicesFilterMaintenance,
        category: ServiceProviderCategory.maintenance,
      ),
      (
        label: l10n.servicesFilterElectrical,
        category: ServiceProviderCategory.electrical,
      ),
      (
        label: l10n.servicesFilterMoving,
        category: ServiceProviderCategory.moving
      ),
      (
        label: l10n.servicesProvidersFilterPlumbing,
        category: ServiceProviderCategory.plumbing,
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in categories)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 7),
              child: ServiceProviderCategoryChip(
                label: item.label,
                selected: _selectedCategory == item.category,
                onTap: () => setState(() => _selectedCategory = item.category),
              ),
            ),
        ],
      ),
    );
  }

  void _openProviderDetails(
    BuildContext context,
    ServiceProvider provider,
    bool isArabic,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceProviderProfileScreen(
          provider: provider,
          isArabic: isArabic,
        ),
      ),
    );
  }
}

Widget _buildHeader(AppLocalizations l10n) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ServiceProviderSmallBadge(
          label: l10n.servicesProvidersPortalBadge,
          icon: Icons.verified_user_outlined,
          background: AppColors.infoBorder,
          foreground: AppColors.ink,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        l10n.servicesProvidersTitle,
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 21,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        l10n.servicesProvidersSubtitle,
        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 11,
        ),
      ),
    ],
  );
}

Widget _buildSummary(AppLocalizations l10n) {
  return Row(
    children: [
      Expanded(
        child: ServiceProvidersSummaryCard(
          value: '18',
          label: l10n.servicesCertifiedProviders,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: ServiceProvidersSummaryCard(
          value: '14',
          label: l10n.servicesAvailableNow,
          showDot: true,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: ServiceProvidersSummaryCard(
          value: '98.6%',
          label: l10n.servicesCommitmentRate,
        ),
      ),
    ],
  );
}

Widget _buildGovernanceNote(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MotionIcon(
          Icons.policy_outlined,
          color: AppColors.ink,
          size: 20,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.servicesProvidersGovernanceTitle,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.servicesProvidersGovernanceMessage,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Applies a supervisor's local override on top of the catalog entry.
ServiceProvider applyProviderState(
  ServiceProvider p,
  ServicesProviderState? state,
) {
  if (state == null) return p;
  return ServiceProvider(
    id: p.id,
    nameAr: p.nameAr,
    nameEn: p.nameEn,
    tradeAr: p.tradeAr,
    tradeEn: p.tradeEn,
    cityAr: p.cityAr,
    cityEn: p.cityEn,
    taskCount: p.taskCount,
    rating: p.rating,
    completionRate: p.completionRate,
    responseTime: p.responseTime,
    phone: p.phone,
    category: p.category,
    icon: p.icon,
    available: state.suspended ? false : (state.available ?? p.available),
    verified: state.verified ?? p.verified,
    featured: p.featured,
    featureAr: p.featureAr,
    featureEn: p.featureEn,
  );
}
