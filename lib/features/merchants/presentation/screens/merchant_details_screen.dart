import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_escalation_sheet.dart';

import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api_data_source.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_advertisement_local_store.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_supervisor_local_store.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_orders_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_server_escalations_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/ads_management_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_supervisor_audit_event.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_conversation_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_pending_operations_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_registration_decision.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class MerchantDetailsScreen extends StatefulWidget {
  final MerchantEntity merchant;
  final bool? isLocallySuspended;

  /// التاجر لسه مستني مراجعة التسجيل: بيظهر شريط قبول / طلب بيانات / رفض،
  /// والصفحة بترجع رسالة القرار للشاشة اللي فتحتها.
  final bool pendingRegistration;

  /// المطلوب من التاجر قبل كده (لو الطلب بانتظار استكمال).
  final String? registrationNote;

  const MerchantDetailsScreen({
    super.key,
    required this.merchant,
    this.isLocallySuspended,
    this.pendingRegistration = false,
    this.registrationNote,
  });

  @override
  State<MerchantDetailsScreen> createState() => _MerchantDetailsScreenState();
}

class _MerchantDetailsScreenState extends State<MerchantDetailsScreen> {
  /// قيمة العمولة الحالية: نسبة أو مبلغ ثابت حسب [_commissionType].
  late double _commissionPercent;

  /// percent | fixed | default
  late String _commissionType;
  late bool _isSuspended;
  Map<String, MerchantAdvertisementStatus> _advertisementStatuses = {};
  List<MerchantSupervisorAuditEvent> _merchantAuditEvents = const [];

  /// فلتر منتجات التاجر في الصفحة (null = الكل).
  MerchantAdvertisementStatus? _productFilter;

  /// بيانات التاجر: بتبدأ من كارت القائمة وبتتحدّث من السيرفر عند الفتح والسحب.
  late MerchantEntity _merchant = widget.merchant;
  MerchantEntity get merchant => _merchant;

  /// رقم التاجر على السيرفر (null = تاجر تجريبي محلي).
  int? get _serverId => int.tryParse(merchant.id);

  bool get _showRegistrationDecision =>
      widget.pendingRegistration && _serverId != null;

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
    _loadMerchant();
  }

  /// يجيب آخر بيانات التاجر من السيرفر (الحالة، العمولة، المنتجات).
  Future<void> _loadMerchant() async {
    final id = _serverId;
    if (id == null) return;
    try {
      final json = await MerchantsApi.details(id);
      // لو الرد ناقص (من غير اسم) نفضل على بيانات القائمة بدل ما نعرض صفحة فاضية.
      if ('${json['storeName'] ?? json['ownerName'] ?? ''}'.trim().isEmpty) return;
      final fresh = MerchantsApiDataSource.fromServerJson(json);
      if (!mounted) return;
      setState(() {
        _merchant = fresh;
        _commissionType = fresh.commissionType;
        _commissionPercent = _commissionType == 'fixed'
            ? (fresh.commissionFixedAmount ?? 0)
            : (fresh.commissionPercent ?? fresh.defaultCommissionPercent ?? 0);
        _isSuspended = fresh.isSuspended ||
            fresh.status == MerchantStatus.temporarilySuspended;
      });
    } on Object catch (error) {
      if (mounted) _showMessage(MerchantsApi.messageOf(error));
    }
  }

  Future<void> _refreshAll() =>
      Future.wait([_loadMerchant(), _refreshMerchantAudit()]);

  /// أسماء الإجراءات اللي السيرفر بيرجعها في سجل الأحداث.
  static String _auditActionLabel(String action) {
    final a = action.toLowerCase();
    if (a.contains('order_cancelled')) {
      return a.contains('merchant') ? 'التاجر ألغى طلب بعد قبوله' : 'المشرف ألغى طلب';
    }
    if (a.contains('reactivat') || a.contains('unsuspend')) return 'رفع الإيقاف';
    if (a.contains('suspend')) return 'إيقاف المتجر';
    if (a.contains('request') && a.contains('info')) return 'طلب استكمال بيانات';
    if (a.contains('reject')) return a.contains('product') ? 'رفض منتج' : 'رفض التسجيل';
    if (a.contains('approve')) return a.contains('product') ? 'قبول منتج' : 'قبول التسجيل';
    if (a.contains('hide')) return 'إخفاء منتج';
    if (a.contains('show')) return 'إظهار منتج';
    if (a.contains('reopen')) return 'إعادة مراجعة منتج';
    if (a.contains('withdraw') || a.contains('recommend')) return 'توصية بطلب سحب';
    if (a.contains('commission')) return 'تعديل العمولة';
    return action;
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
          // تصعيد مشكلة التاجر ده للمدير التنفيذي (التاجر متحدد مسبقًا).
          if (_serverId != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: TextButton.icon(
                onPressed: () => MerchantEscalationSheet.show(
                  context,
                  merchantId: _serverId,
                  merchantName: merchant.getName(isArabic),
                  initialKind: _isSuspended ? 'unblock' : 'violation',
                ),
                icon: const Icon(Icons.campaign_outlined, size: 18),
                label: const Text('تصعيد', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(foregroundColor: AppColors.dangerDark),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _showRegistrationDecision
          ? MerchantRegistrationDecisionBar(
              merchantId: _serverId!,
              merchantName: merchant.getName(isArabic),
              note: widget.registrationNote,
            )
          : null,
      body: BrandRefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          ScrollFx(child: _buildSummaryCard(l10n, isArabic)),
          const SizedBox(height: 14),
          // الطلبات والتعليق والمراسلة لتاجر متفعّل بس، مش لتسجيل لسه بيتراجع.
          if (!_showRegistrationDecision) ...[
            ScrollFx(child: _buildActionButtons(l10n)),
            const SizedBox(height: 14),
          ],
          ScrollFx(child: _buildSettingsCard(l10n)),
          const SizedBox(height: 14),
          ScrollFx(child: _buildBusinessInfoCard(l10n, isArabic)),
          const SizedBox(height: 14),
          ScrollFx(child: _buildAdvertisementsCard(l10n, isArabic)),
          const SizedBox(height: 14),
          ScrollFx(child: _buildInvestigationHistoryCard(l10n, isArabic)),
        ],
      ),
      ),
    );
  }

  /// لون التطبيق (بيتغير مع الثيم الفاتح والغامق) ودرجة خفيفة منه للخلفيات.
  Color get _brand => AppColors.primaryDark;
  Color get _brandTint => AppColors.primaryDark.withValues(alpha: 0.08);

  Widget _buildInvestigationHistoryCard(AppLocalizations l10n, bool isArabic) {
    final events = _merchantAuditEvents;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            isArabic
                ? 'سجل التحقيقات والإجراءات'
                : 'Investigation & action history',
            Icons.history,
          ),
          const SizedBox(height: 12),
          if (events.isEmpty)
            Text(
              isArabic
                  ? 'لا توجد إجراءات رقابية مسجلة لهذا التاجر حتى الآن.'
                  : 'No supervisory actions have been recorded for this merchant yet.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            )
          else
            for (var i = 0; i < events.length; i++)
              _timelineItem(events[i], isLast: i == events.length - 1),
          const SizedBox(height: 8),
          Text(
            isArabic
                ? 'إجراءات المشرفين على التاجر ده من السيرفر.'
                : 'Supervisor actions on this merchant, from the server.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  /// عنصر في الخط الزمني لسجل الإجراءات: نقطة ملونة حسب نوع الإجراء وخط بينها وبين اللي بعدها.
  Widget _timelineItem(MerchantSupervisorAuditEvent event, {required bool isLast}) {
    final dot = _auditDotColor(event.action);
    final localizations = MaterialLocalizations.of(context);
    final when =
        '${localizations.formatMediumDate(event.occurredAt)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.occurredAt))}';
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 16,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: dot.withValues(alpha: 0.25),
                      width: 3,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.cardBorder,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _auditActionLabel(event.action),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (event.details.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      event.details,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    when,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 10.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _auditDotColor(String action) {
    final a = action.toLowerCase();
    if (a.contains('reactivat') || a.contains('unsuspend') || a.contains('approve')) {
      return AppColors.success;
    }
    if (a.contains('suspend') || a.contains('reject') || a.contains('cancel')) {
      return AppColors.danger;
    }
    if (a.contains('hide') || a.contains('request') || a.contains('withdraw')) {
      return AppColors.warning;
    }
    return _brand;
  }

  Widget _buildSummaryCard(AppLocalizations l10n, bool isArabic) {
    final location = merchant.getLocation(isArabic);
    final activeCount = (merchant.activeAdsCount ??
            _countAds(MerchantAdvertisementStatus.approved))
        .toString();
    final reviewCount = (merchant.underReviewAdsCount ??
            _countAds(MerchantAdvertisementStatus.underReview))
        .toString();
    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // شريط رفيع بلون التطبيق في أول الكارت.
          Container(height: 6, color: _brand),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: _brandTint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _headerLogo(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            merchant.getName(isArabic),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.merchantInfoAccreditedCategory(
                              merchant.getCategory(isArabic),
                            ),
                            maxLines: 2,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          if (location.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                MotionIcon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    location,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _badge(
                      _statusLabel(l10n),
                      _isSuspended
                          ? AppColors.dangerLight
                          : AppColors.successLight,
                      _isSuspended ? AppColors.dangerDark : AppColors.successDark,
                    ),
                    _merchantTierBadge(l10n, merchant.isFeatured),
                    _livePill(l10n),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _statTile(
                      merchant.adsCount.toString(),
                      l10n.merchantInfoTotalAds,
                      _brandTint,
                      _brand,
                    ),
                    const SizedBox(width: 8),
                    _statTile(
                      activeCount,
                      l10n.merchantInfoStatusActive,
                      AppColors.successLight,
                      AppColors.successDark,
                    ),
                    const SizedBox(width: 8),
                    _statTile(
                      reviewCount,
                      l10n.merchantInfoStatusUnderAudit,
                      AppColors.warningLight,
                      AppColors.warningDark,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _livePill(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _brandTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(Icons.circle, color: AppColors.success, size: 8),
          const SizedBox(width: 6),
          Text(
            l10n.merchantInfoLiveMonitoring,
            style: TextStyle(
              color: _brand,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile(String value, String label, Color background, Color foreground) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CountText(
              value,
              style: TextStyle(
                color: foreground,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  /// صورة المنتج في قايمة منتجات التاجر، وإلا أيقونة المنتجات.
  Widget _productThumb(MerchantAdvertisement ad) {
    final icon = Center(
      child: MotionIcon(merchant.adsIcon, color: AppColors.ink, size: 20),
    );
    final url = ad.imageUrl;
    if (url == null || url.isEmpty) return icon;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: 52,
      height: 52,
      cacheWidth: (52 * MediaQuery.devicePixelRatioOf(context)).round(),
      errorBuilder: (context, error, stack) => icon,
    );
  }

  /// صورة المحل في رأس الصفحة، وإلا أيقونة النشاط.
  Widget _headerLogo() {
    final icon = MotionIcon(
      merchant.logoIcon ?? merchant.categoryIcon,
      size: 34,
      color: _brand,
    );
    final url = merchant.logoUrl;
    if (url == null || url.isEmpty) return icon;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: 72,
      height: 72,
      errorBuilder: (context, error, stack) => Center(child: icon),
    );
  }

  Widget _buildActionButtons(AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: _serverId != null
              ? _actionButton(
                  'طلبات التاجر',
                  Icons.receipt_long_outlined,
                  AppColors.surface,
                  AppColors.ink,
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MerchantOrdersScreen(
                        merchantId: _serverId!,
                        merchantName: merchant.getName(l10n.localeName.startsWith('ar')),
                      ),
                    ),
                  ),
                  border: AppColors.cardBorder,
                )
              : _actionButton(
                  l10n.merchantInfoPendingOperations,
                  Icons.pause,
                  AppColors.surface,
                  AppColors.ink,
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          MerchantPendingOperationsScreen(merchant: merchant),
                    ),
                  ),
                  border: AppColors.cardBorder,
                ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _actionButton(
            _isSuspended
                ? l10n.merchantUnsuspendAction
                : l10n.merchantInfoSuspendTemporarily,
            _isSuspended
                ? Icons.play_circle_outline
                : Icons.warning_amber_rounded,
            _isSuspended ? AppColors.successDark : AppColors.warningLight,
            _isSuspended ? Colors.white : AppColors.warningDark,
            _isSuspended ? _liftMerchantSuspension : _showSuspensionSheet,
            border: _isSuspended ? null : AppColors.warningBorder,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _actionButton(
            l10n.merchantInfoMessageMerchant,
            Icons.chat_bubble_outline,
            _brand,
            Colors.white,
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                // تاجر من السيرفر: محادثة حقيقية بتوصله؛ الوضع التجريبي محلي.
                builder: (_) => _serverId != null
                    ? AdOwnerChatScreen(
                        adId: 0,
                        openPath: ApiEndpoints.merchantChat(_serverId!),
                        title: merchant.getName(l10n.localeName.startsWith('ar')),
                        subtitle: l10n.localeName.startsWith('ar') ? 'تاجر' : 'Merchant',
                      )
                    : MerchantConversationScreen(merchant: merchant),
              ),
            ),
          ),
        ),
      ],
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
      builder: (_) => _MerchantSuspensionSheet(merchant: merchant),
    );
    if (result == null || !mounted) return;
    try {
      // السبب اللي المشرف كتبه بيوصل للتاجر، ونوع الإيقاف (لحين التصحيح / 7 أيام / قانوني) معاه.
      // نوع الإيقاف (لحين التصحيح / 7 أيام / قانوني) = violationType،
      // والتفاصيل اللي المشرف كتبها = violationDescription وبتوصل للتاجر.
      await MerchantSupervisorLocalStore.setMerchantSuspended(
        merchantId: merchant.id,
        merchantName: merchant.getName(isArabic),
        isSuspended: true,
        action: result.reason,
        details: result.details.isEmpty ? 'مخالفة لسياسة المنصة' : result.details,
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

  /// زرار إجراء سريع: أيقونة فوق النص، وإطار اختياري للأزرار الفاتحة.
  Widget _actionButton(
    String title,
    IconData icon,
    Color background,
    Color foreground,
    VoidCallback onPressed, {
    Color? border,
  }) {
    return SizedBox(
      height: 78,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          side: border == null ? null : BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            MotionIcon(icon, size: 22),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  static String _num(double v) => v.truncateToDouble() == v ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// العمولة الحالية: القيمة بخط كبير ووصف نوعها (نسبة خاصة / مبلغ ثابت / النسبة العامة).
  (String, String) get _commissionDisplay => switch (_commissionType) {
        'fixed' => ('${_num(_commissionPercent)} ج.م', 'مبلغ ثابت على كل طلب'),
        'percent' => ('${_num(_commissionPercent)}%', 'نسبة خاصة بالتاجر من كل طلب'),
        _ => (
            '${_num(merchant.defaultCommissionPercent ?? _commissionPercent)}%',
            'النسبة العامة للمنصة',
          ),
      };

  /// العمولة بيحددها المدير التنفيذي بس (عامة + خاصة لكل تاجر)، هنا للعرض.
  Widget _buildSettingsCard(AppLocalizations l10n) {
    final (value, caption) = _commissionDisplay;
    final serverLabel = merchant.commissionLabel;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading('عمولة المنصة على التاجر', Icons.payments_outlined),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _brandTint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: _brand,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        caption,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (serverLabel != null && serverLabel.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          serverLabel,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: MotionIcon(Icons.lock_outline, color: AppColors.textSecondary, size: 14),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'العمولة بتتخصم من كل طلب قبل ما الفلوس تنزل محفظة التاجر، والمدير التنفيذي هو اللي بيحددها.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 11, height: 1.6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessInfoCard(AppLocalizations l10n, bool isArabic) {
    final phone = (merchant.contactPhone ?? '').trim();
    final email = (merchant.contactEmail ?? '').trim();
    final hasPhone = phone.isNotEmpty;
    final hasEmail = email.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          _sectionHeading(
            l10n.merchantInfoVerification,
            Icons.verified_user_outlined,
            badge: merchant.status == MerchantStatus.activeVerified
                ? l10n.merchantInfoVerifiedBadge
                : null,
          ),
          const SizedBox(height: 6),
          _infoRow(
            Icons.person_outline,
            l10n.merchantInfoOwner,
            (isArabic ? merchant.ownerName : merchant.ownerNameEn) ??
                l10n.merchantInfoNotProvided,
          ),
          _infoRow(
            Icons.phone_outlined,
            l10n.merchantInfoPhone,
            hasPhone ? phone : l10n.merchantInfoNotProvided,
            actionIcon: hasPhone ? Icons.call_outlined : null,
            actionTooltip: isArabic ? 'اتصال' : 'Call',
            onAction: hasPhone ? () => _callMerchant(phone) : null,
          ),
          _infoRow(
            Icons.email_outlined,
            l10n.merchantInfoEmail,
            hasEmail ? email : l10n.merchantInfoNotProvided,
            actionIcon: hasEmail ? Icons.copy_rounded : null,
            actionTooltip: isArabic ? 'نسخ' : 'Copy',
            onAction: hasEmail ? () => _copyText(email, isArabic) : null,
          ),
          _infoRow(
            Icons.calendar_today_outlined,
            l10n.merchantInfoJoinedDate,
            (isArabic ? merchant.joinedDate : merchant.joinedDateEn) ??
                l10n.merchantInfoNotProvided,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Future<void> _callMerchant(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      final launched = await launchUrl(uri);
      if (!launched && mounted) {
        _showMessage(AppLocalizations.of(context)!.merchantInfoActionUnavailable);
      }
    } on Object catch (error) {
      if (mounted) _showMessage(error.toString());
    }
  }

  Future<void> _copyText(String text, bool isArabic) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AppSnackBar.showSuccess(context, isArabic ? 'تم النسخ' : 'Copied');
  }

  /// فلتر منتجات التاجر في الصفحة (null = الكل).
  bool _matchesProductFilter(MerchantAdvertisement ad) {
    final filter = _productFilter;
    if (filter == null) return true;
    final status = _advertisementStatus(ad);
    if (filter == MerchantAdvertisementStatus.underReview) {
      return status == MerchantAdvertisementStatus.underReview ||
          status == MerchantAdvertisementStatus.awaitingFinance ||
          status == MerchantAdvertisementStatus.awaitingManagement;
    }
    return status == filter;
  }

  Widget _productFilterChip(String label, MerchantAdvertisementStatus? value) {
    final selected = _productFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _productFilter = value),
      selectedColor: _brand,
      backgroundColor: AppColors.surface,
      side: BorderSide(color: selected ? _brand : AppColors.cardBorder),
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildAdvertisementsCard(AppLocalizations l10n, bool isArabic) {
    final ads = merchant.recentAdvertisements;
    final visible = ads.where(_matchesProductFilter).toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            isArabic ? 'منتجات التاجر' : 'Merchant products',
            Icons.inventory_2_outlined,
            trailing: l10n.merchantInfoShowAll(merchant.adsCount.toString()),
            onTrailingTap: () => _openProducts(l10n, isArabic),
          ),
          const SizedBox(height: 10),
          if (ads.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.merchantInfoNoAds, textAlign: TextAlign.center),
            )
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _productFilterChip(isArabic ? 'الكل' : 'All', null),
                _productFilterChip(
                  l10n.merchantInfoAdApproved,
                  MerchantAdvertisementStatus.approved,
                ),
                _productFilterChip(
                  l10n.merchantInfoAdUnderReview,
                  MerchantAdvertisementStatus.underReview,
                ),
                _productFilterChip(
                  l10n.merchantInfoAdRejected,
                  MerchantAdvertisementStatus.rejected,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  isArabic ? 'مفيش منتجات بالحالة دي' : 'No products with this status',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ),
            ...visible.map((ad) => _productRow(l10n, ad, isArabic)),
          ],
        ],
      ),
    );
  }

  Widget _productRow(AppLocalizations l10n, MerchantAdvertisement ad, bool isArabic) {
    final status = _advertisementStatus(ad);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => _openProduct(ad),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighlight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _productThumb(ad),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ad.getTitle(isArabic),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${ad.reference} • ${ad.price} ${l10n.finRequestCurrency}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _badge(
                  _advertisementStatusLabel(l10n, status),
                  _advertisementStatusBackground(status),
                  _advertisementStatusForeground(status),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// كل منتجات التاجر (حقيقية من السيرفر) مع القبول والرفض والتعليق.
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

  Widget _sectionHeading(
    String title,
    IconData icon, {
    String? trailing,
    VoidCallback? onTrailingTap,
    String? badge,
  }) {
    return Row(
      children: [
        MotionIcon(icon, color: _brand, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.bold,
              fontSize: 14.5,
            ),
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: 8),
          _badge(badge, AppColors.successLight, AppColors.successDark),
        ],
        if (trailing != null) ...[
          const SizedBox(width: 8),
          Flexible(
            child: TextButton(
              onPressed: onTrailingTap,
              style: TextButton.styleFrom(
                foregroundColor: _brand,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(44, 40),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      trailing,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const MotionIcon(Icons.chevron_right, size: 16),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// سطر بيانات: أيقونة ملونة، العنوان والقيمة، وزرار اختياري (اتصال / نسخ).
  Widget _infoRow(
    IconData icon,
    String title,
    String value, {
    bool isLast = false,
    IconData? actionIcon,
    String? actionTooltip,
    VoidCallback? onAction,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _brandTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: MotionIcon(icon, size: 18, color: _brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                CountText(
                  value,
                  textAlign: TextAlign.start,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (actionIcon != null && onAction != null) ...[
            const SizedBox(width: 8),
            IconButton(
              onPressed: onAction,
              tooltip: actionTooltip,
              icon: MotionIcon(actionIcon, size: 18, color: _brand),
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                side: BorderSide(color: AppColors.cardBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _merchantTierBadge(AppLocalizations l10n, bool isFeatured) {
    final foreground =
        isFeatured ? AppColors.warningDark : AppColors.textSecondary;
    return _badge(
      isFeatured ? l10n.merchantFeaturedBadge : l10n.merchantStandardBadge,
      isFeatured ? AppColors.warningBorder : AppColors.surfaceLight,
      foreground,
    );
  }

  Widget _badge(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: foreground,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      );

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
                                trailing: _badge(
                                  _advertisementStatusLabel(
                                    l10n,
                                    _advertisementStatus(ad),
                                  ),
                                  _advertisementStatusBackground(
                                    _advertisementStatus(ad),
                                  ),
                                  _advertisementStatusForeground(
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

  String _advertisementStatusLabel(
    AppLocalizations l10n,
    MerchantAdvertisementStatus status,
  ) =>
      switch (status) {
        MerchantAdvertisementStatus.approved => l10n.merchantInfoAdApproved,
        MerchantAdvertisementStatus.awaitingFinance =>
          l10n.adsPremiumWaitingFinance,
        MerchantAdvertisementStatus.awaitingManagement =>
          l10n.adsPremiumWaitingManagement,
        MerchantAdvertisementStatus.underReview =>
          l10n.merchantInfoAdUnderReview,
        MerchantAdvertisementStatus.rejected => l10n.merchantInfoAdRejected,
        MerchantAdvertisementStatus.frozen => l10n.merchantInfoAdFrozen,
        MerchantAdvertisementStatus.hidden => l10n.merchantInfoAdHidden,
      };

  Color _advertisementStatusBackground(
    MerchantAdvertisementStatus status,
  ) =>
      switch (status) {
        MerchantAdvertisementStatus.approved => AppColors.successBorder,
        MerchantAdvertisementStatus.awaitingFinance ||
        MerchantAdvertisementStatus.awaitingManagement =>
          AppColors.infoLight,
        MerchantAdvertisementStatus.underReview => AppColors.warningBorder,
        MerchantAdvertisementStatus.rejected => AppColors.dangerLight,
        MerchantAdvertisementStatus.frozen => AppColors.surfaceHighlight,
        MerchantAdvertisementStatus.hidden => AppColors.surfaceHighlight,
      };

  Color _advertisementStatusForeground(
    MerchantAdvertisementStatus status,
  ) =>
      switch (status) {
        MerchantAdvertisementStatus.approved => AppColors.success,
        MerchantAdvertisementStatus.awaitingFinance ||
        MerchantAdvertisementStatus.awaitingManagement =>
          AppColors.info,
        MerchantAdvertisementStatus.underReview => AppColors.warningDark,
        MerchantAdvertisementStatus.rejected => AppColors.danger,
        MerchantAdvertisementStatus.frozen => AppColors.warningDark,
        MerchantAdvertisementStatus.hidden => AppColors.textSecondary,
      };

  void _showMessage(String message) {
    AppSnackBar.showInfo(context, message);
  }
}

class _MerchantSuspensionSheet extends StatefulWidget {
  final MerchantEntity merchant;

  const _MerchantSuspensionSheet({required this.merchant});

  @override
  State<_MerchantSuspensionSheet> createState() =>
      _MerchantSuspensionSheetState();
}

class _MerchantSuspensionSheetState extends State<_MerchantSuspensionSheet> {
  final TextEditingController _detailsController = TextEditingController();
  int _selectedReason = 0;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .92,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.cardBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          onPressed: () => Navigator.pop(context),
                          icon: const MotionIcon(Icons.close),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                l10n.merchantSuspendTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                l10n.merchantSuspendSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: _badge(
                            l10n.merchantSuspendBadge,
                            AppColors.dangerBorder,
                            AppColors.dangerDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  children: [
                    ScrollFx(child: _buildMerchantCard(l10n, isArabic)),
                    const SizedBox(height: 12),
                    ScrollFx(child: _buildDetailsCard(l10n)),
                    const SizedBox(height: 12),
                    ScrollFx(child: _buildDurationCard(l10n)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: () => _confirmSuspension(l10n),
                        icon: const MotionIcon(Icons.block),
                        label: Text(l10n.merchantSuspendConfirm),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.dangerDark,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.surfaceHighlight,
                          foregroundColor: AppColors.ink,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(l10n.merchantSuspendCancel),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMerchantCard(AppLocalizations l10n, bool isArabic) {
    return _sheetCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      widget.merchant.getName(isArabic),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${l10n.crShortLabel}: ${widget.merchant.crNumber}',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9,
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
                  borderRadius: BorderRadius.circular(12),
                ),
                child: MotionIcon(
                  widget.merchant.logoIcon ?? widget.merchant.categoryIcon,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionIcon(Icons.info, color: AppColors.dangerDark, size: 17),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.merchantSuspendImpact,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard(AppLocalizations l10n) {
    return _sheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            l10n.merchantSuspendDetails,
            Icons.menu,
            trailing: l10n.merchantSuspendCharacterCount(
              _detailsController.text.length.toString(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _detailsController,
            maxLength: 500,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l10n.merchantSuspendDetailsHint,
              hintMaxLines: 3,
              filled: true,
              fillColor: AppColors.surfaceLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              counterText: '',
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              MotionIcon(Icons.visibility_outlined,
                  color: AppColors.textSecondary, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.merchantSuspendPrivateNote,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDurationCard(AppLocalizations l10n) {
    final reasons = [
      l10n.merchantSuspendReasonCorrection,
      l10n.merchantSuspendReasonDuration,
      l10n.merchantSuspendReasonLegal,
    ];
    final descriptions = [
      l10n.merchantSuspendReasonCorrectionDescription,
      l10n.merchantSuspendReasonDurationDescription,
      l10n.merchantSuspendReasonLegalDescription,
    ];
    final icons = [
      Icons.radio_button_checked,
      Icons.calendar_today_outlined,
      Icons.gavel_outlined,
    ];

    return _sheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(l10n.merchantSuspendDuration, Icons.info_outline),
          const SizedBox(height: 8),
          for (var index = 0; index < reasons.length; index++) ...[
            if (index > 0) const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(() => _selectedReason = index),
              borderRadius: BorderRadius.circular(11),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: _selectedReason == index
                        ? AppColors.infoBorder
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    MotionIcon(
                      _selectedReason == index
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: _selectedReason == index
                          ? AppColors.ink
                          : AppColors.cardBorder,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    MotionIcon(
                      icons[index],
                      color: _selectedReason == index
                          ? AppColors.ink
                          : AppColors.textSecondary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            reasons[index],
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            descriptions[index],
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: AppColors.info,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sheetCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: child,
    );
  }

  Widget _sectionHeading(String title, IconData icon, {String? trailing}) {
    return Row(
      children: [
        MotionIcon(icon, color: AppColors.info, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 58,
            child: Text(
              trailing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 9,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _badge(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _confirmSuspension(AppLocalizations l10n) {
    final reasons = [
      l10n.merchantSuspendReasonCorrection,
      l10n.merchantSuspendReasonDuration,
      l10n.merchantSuspendReasonLegal,
    ];
    Navigator.of(context).pop((
      reason: reasons[_selectedReason],
      details: _detailsController.text.trim(),
      // التعليق المحدد بمدة بيترفع تلقائي على السيرفر بعد 7 أيام؛ الباقي لحد ما المشرف يرفعه.
      days: _selectedReason == 1 ? 7 : null,
    ));
  }
}
