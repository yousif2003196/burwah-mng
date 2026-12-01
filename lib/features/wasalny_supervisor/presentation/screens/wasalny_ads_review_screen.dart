import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_ad.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/controllers/wasalny_ads_cubit.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_ad_details_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_ads/wasalny_ad_card.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_ads/wasalny_ads_header.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_ads/wasalny_reason_dialog.dart';

enum _WasalnyAdsFilter { all, pending, edit, approved, archived }

class WasalnyAdsReviewScreen extends StatefulWidget {
  /// When set, this ad's details open automatically after loading (from the
  /// promotion tab).
  final String? openAdId;

  const WasalnyAdsReviewScreen({super.key, this.openAdId});

  @override
  State<WasalnyAdsReviewScreen> createState() => _WasalnyAdsReviewScreenState();
}

class _WasalnyAdsReviewScreenState extends State<WasalnyAdsReviewScreen> {
  _WasalnyAdsFilter _filter = _WasalnyAdsFilter.all;
  bool _showArchive = false;
  bool _openedFocus = false;

  /// المعتمد النهارده فعلًا (من سجل القرارات: SupervisorUsed/reports?period=today).
  int? _approvedToday;

  @override
  void initState() {
    super.initState();
    _loadApprovedToday();
  }

  Future<void> _loadApprovedToday() async {
    if (!AuthSession.isSignedIn) return;
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(
        ApiEndpoints.usedReports,
        queryParameters: {'period': 'today'},
      );
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final approved = data is Map ? (data['approved'] as num?)?.toInt() : null;
      if (mounted && approved != null) setState(() => _approvedToday = approved);
    } on Object catch (error) {
      debugPrint('Wasalny approved-today count unavailable: $error');
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      context.read<WasalnyAdsCubit>().refresh(),
      _loadApprovedToday(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    return BlocBuilder<WasalnyAdsCubit, WasalnyAdsState>(
      builder: (context, state) {
        if (state is WasalnyAdsLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state is WasalnyAdsLoadFailure) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.wasalnyAdsLoadError),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: context.read<WasalnyAdsCubit>().loadAds,
                  child: Text(l10n.retryLoadMerchants),
                ),
              ],
            ),
          );
        }
        if (state is! WasalnyAdsLoaded) return const SizedBox.shrink();
        final pendingCount = state.ads
            .where((ad) =>
                ad.status == WasalnyAdStatus.pending ||
                ad.status == WasalnyAdStatus.awaitingApproval)
            .length;
        final visibleAds = _filteredAds(state.ads);
        if (widget.openAdId != null && !_openedFocus) {
          _openedFocus = true;
          final cubit = context.read<WasalnyAdsCubit>();
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            final target = await cubit.findAd(widget.openAdId!);
            if (!mounted) return;
            if (target != null) {
              _openDetails(target, isArabic, l10n);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(isArabic ? 'تعذر فتح الإعلان' : 'Could not open the ad'),
              ));
            }
          });
        }
        return Directionality(
          textDirection: isArabic ? ui.TextDirection.rtl : ui.TextDirection.ltr,
          child: BrandRefreshIndicator(
            onRefresh: _refreshAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              ScrollFx(child: WasalnyAdsPageHeader(l10n: l10n)),
              const SizedBox(height: 14),
              ScrollFx(child: Row(
                children: [
                  Expanded(
                    child: WasalnyAdsMetricCard(
                      label: l10n.wasalnyAdsPendingToday,
                      count: pendingCount,
                      icon: Icons.hourglass_top_rounded,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: WasalnyAdsMetricCard(
                      label: l10n.wasalnyAdsApprovedToday,
                      count: _approvedToday,
                      icon: Icons.task_alt_rounded,
                      color: AppColors.successDark,
                    ),
                  ),
                ],
              )),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(isArabic ? 'قيد المراجعة' : 'Pending review'),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(isArabic ? 'الأرشيف' : 'Archive'),
                    ),
                  ],
                  selected: {_showArchive},
                  onSelectionChanged: (v) => setState(() {
                    _showArchive = v.first;
                    _filter = _WasalnyAdsFilter.all;
                  }),
                ),
              ),
              if (_showArchive) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _WasalnyAdsFilter.values
                        .where((f) => f != _WasalnyAdsFilter.pending)
                        .map(
                          (filter) => Padding(
                            padding: const EdgeInsetsDirectional.only(end: 7),
                            child: ChoiceChip(
                              label: Text(_filterLabel(filter, l10n)),
                              selected: _filter == filter,
                              onSelected: (_) =>
                                  setState(() => _filter = filter),
                              selectedColor: AppColors.primaryDark,
                              labelStyle: TextStyle(
                                color: _filter == filter
                                    ? Colors.white
                                    : AppColors.textSecondary,
                                fontSize: 11,
                              ),
                              side: BorderSide.none,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (visibleAds.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Text(
                    l10n.wasalnyAdsEmpty,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              for (final ad in visibleAds) ...[
                WasalnyAdCard(
                  ad: ad,
                  onApprove: () => _approveAd(ad, l10n),
                  onRequestEdit: () => _askReason(
                    ad,
                    WasalnyAdStatus.editRequested,
                    l10n,
                  ),
                  onReject: () => _askReason(
                    ad,
                    WasalnyAdStatus.rejected,
                    l10n,
                  ),
                  onSuspend: () => _askReason(
                    ad,
                    WasalnyAdStatus.suspended,
                    l10n,
                  ),
                  onRestore: () => _confirmRestore(ad, l10n),
                  onOpen: () => _openDetails(ad, isArabic, l10n),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 4),
              Text(
                l10n.wasalnyAdsAuditNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
          )),
        );
      },
    );
  }

  List<WasalnyAd> _filteredAds(List<WasalnyAd> ads) {
    final result = ads.where((ad) {
        final isPending = ad.status == WasalnyAdStatus.pending ||
            ad.status == WasalnyAdStatus.awaitingApproval;
        if (!_showArchive) return isPending;
        if (isPending) return false;
        return switch (_filter) {
          _WasalnyAdsFilter.all || _WasalnyAdsFilter.pending => true,
          _WasalnyAdsFilter.edit => ad.status == WasalnyAdStatus.rejected ||
              ad.status == WasalnyAdStatus.editRequested,
          _WasalnyAdsFilter.approved => ad.status == WasalnyAdStatus.approved,
          _WasalnyAdsFilter.archived => ad.status == WasalnyAdStatus.hidden ||
              ad.status == WasalnyAdStatus.suspended,
        };
    }).toList()
      ..sort((a, b) {
        final aPending = a.status == WasalnyAdStatus.pending ||
            a.status == WasalnyAdStatus.awaitingApproval;
        final bPending = b.status == WasalnyAdStatus.pending ||
            b.status == WasalnyAdStatus.awaitingApproval;
        if (aPending != bPending) return aPending ? -1 : 1;
        return b.submittedAt.compareTo(a.submittedAt);
      });
    return result;
  }

  String _filterLabel(_WasalnyAdsFilter filter, AppLocalizations l10n) =>
      switch (filter) {
        _WasalnyAdsFilter.all => l10n.wasalnyAdsFilterAll,
        _WasalnyAdsFilter.pending => l10n.wasalnyAdsFilterPending,
        _WasalnyAdsFilter.edit => l10n.wasalnyAdsFilterEdit,
        _WasalnyAdsFilter.approved => l10n.wasalnyAdsFilterApproved,
        _WasalnyAdsFilter.archived =>
          l10n.localeName.startsWith('ar') ? 'الأرشيف' : 'Archive',
      };

  Future<bool> _askReason(
    WasalnyAd ad,
    WasalnyAdStatus status,
    AppLocalizations l10n,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => WasalnyReasonDialog(status: status, l10n: l10n),
    );
    if (!mounted || reason == null) return false;
    return _decide(ad, status, l10n, note: reason);
  }

  Future<void> _openDetails(
    WasalnyAd ad,
    bool isArabic,
    AppLocalizations l10n,
  ) {
    // The review timer starts when the ad is opened.
    ReviewTimer.open('ad', ad.id);
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => WasalnyAdDetailsScreen(
          ad: ad,
          isArabic: isArabic,
          onAction: (status) async {
            if (status == WasalnyAdStatus.approved) {
              return _approveAd(ad, l10n);
            }
            return _askReason(ad, status, l10n);
          },
        ),
      ),
    );
  }
  /// "إعادة للمراجعة" على إعلان منشور بتشيله من النشر، فبنأكد الأول.
  Future<bool> _confirmRestore(WasalnyAd ad, AppLocalizations l10n) async {
    final ar = l10n.localeName.startsWith('ar');
    final published = ad.status == WasalnyAdStatus.approved;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(ar ? 'إعادة الإعلان للمراجعة؟' : 'Return the ad to review?'),
        content: Text(
          published
              ? (ar
                  ? 'الإعلان منشور دلوقتي، وهيتشال من التطبيق لحد ما يتراجع تاني.'
                  : 'This ad is live. It will be unpublished until it is reviewed again.')
              : (ar
                  ? 'الإعلان هيرجع لقائمة قيد المراجعة.'
                  : 'The ad goes back to the pending list.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.productCancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.productConfirmAction),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    return _decide(ad, WasalnyAdStatus.pending, l10n);
  }


  Future<bool> _approveAd(WasalnyAd ad, AppLocalizations l10n) =>
      _decide(ad, WasalnyAdStatus.approved, l10n);

  Future<bool> _decide(
    WasalnyAd ad,
    WasalnyAdStatus status,
    AppLocalizations l10n, {
    String? note,
  }) async {
    final cubit = context.read<WasalnyAdsCubit>();
    final success = await cubit.decide(
          id: ad.id,
          status: status,
          decisionNote: note,
        );
    if (!mounted) return false;
    if (success) _loadApprovedToday();
    final serverError = cubit.lastError;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? switch (status) {
                  WasalnyAdStatus.approved => l10n.wasalnyAdsApproved,
                  WasalnyAdStatus.hidden => l10n.wasalnyAdsHidden,
                  WasalnyAdStatus.rejected => l10n.wasalnyAdsRejected,
                  WasalnyAdStatus.suspended => l10n.wasalnyAdsSuspended,
                  WasalnyAdStatus.editRequested => l10n.wasalnyAdsEditRequested,
                  _ => l10n.wasalnyAdsUpdated,
                }
              : (serverError ?? l10n.wasalnyAdsUpdateError),
        ),
      ),
    );
    return success;
  }
}
