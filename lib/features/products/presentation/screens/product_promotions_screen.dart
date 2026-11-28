import 'dart:ui' as ui;

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/products/presentation/screens/promoted_ad_review_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_promoted_ad_review_screen.dart';

import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/data/datasources/product_promotion_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/domain/repositories/product_supervisor_audit_repository.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/presentation/widgets/promotions/promotions_parts.dart';
import 'package:barwah_app/features/products/presentation/widgets/promotions/promotions_promotion_request_card.dart';

class ProductPromotionsScreen extends StatefulWidget {
  final bool isWasalny;

  const ProductPromotionsScreen({
    super.key,
    this.isWasalny = false,
  });

  @override
  State<ProductPromotionsScreen> createState() =>
      _ProductPromotionsScreenState();
}

class _ProductPromotionsScreenState extends State<ProductPromotionsScreen> {
  late List<ProductPromotionRequest> _requests;
  PromotionsPromotionFilter _filter = PromotionsPromotionFilter.pending;
  bool _isSaving = false;
  bool _isLoading = true;

  // VIP ad limit in the home banner (set by the head of supervisors) plus the
  // running and waiting counts.
  int? _vipLimit;
  int _vipRunning = 0;
  int _vipWaiting = 0;

  @override
  void initState() {
    super.initState();
    _requests = const [];
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    try {
      final requests = await sl<ProductPromotionApiDataSource>().load();
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _isLoading = false;
      });
      await _loadVipSettings();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'product promotions',
          context: ErrorDescription('while loading saved promotion requests'),
        ),
      );
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadVipSettings() async {
    try {
      final settings = await sl<ProductPromotionApiDataSource>().loadVipSettings();
      if (!mounted) return;
      setState(() {
        _vipLimit = settings.limit;
        _vipRunning = settings.running;
        _vipWaiting = settings.waiting;
      });
    } catch (_) {
      // The card stays hidden if the setting can't be loaded.
    }
  }

  List<ProductPromotionRequest> _visibleRequests() {
    final filtered = _requests.where((request) {
      return switch (_filter) {
        PromotionsPromotionFilter.all => true,
        PromotionsPromotionFilter.pending =>
          request.status == ProductPromotionStatus.pending,
        PromotionsPromotionFilter.active =>
          request.status == ProductPromotionStatus.active,
        // Archive: every request with a decision (approved, rejected, suspended
        // or ended).
        PromotionsPromotionFilter.completed =>
          request.status != ProductPromotionStatus.pending,
      };
    }).toList();
    filtered.sort((a, b) {
      final aPending = a.status == ProductPromotionStatus.pending;
      final bPending = b.status == ProductPromotionStatus.pending;
      if (aPending != bPending) return aPending ? -1 : 1;
      return b.requestedAt.compareTo(a.requestedAt);
    });
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final pendingCount = _requests
        .where((request) => request.status == ProductPromotionStatus.pending)
        .length;
    final activeCount = _requests
        .where((request) => request.status == ProductPromotionStatus.active)
        .length;
    final visibleRequests = _visibleRequests();

    return Directionality(
      textDirection: isArabic ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : BrandRefreshIndicator(
            onRefresh: () async {
    await _loadRequests();
    await _loadVipSettings();
  },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                ScrollFx(child: PromotionsIntro(l10n: l10n, isWasalny: widget.isWasalny)),
                const SizedBox(height: 12),
                ScrollFx(child: Row(
                  children: [
                    Expanded(
                      child: PromotionsSummaryCard(
                        label: l10n.productPromotionPending,
                        value: pendingCount.toString(),
                        icon: Icons.pending_actions_outlined,
                        tint: AppColors.warningBorder,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PromotionsSummaryCard(
                        label: l10n.productPromotionActive,
                        value: activeCount.toString(),
                        icon: Icons.bolt_rounded,
                        tint: AppColors.successBorder,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PromotionsSummaryCard(
                        label: l10n.productPromotionTotal,
                        value: _requests.length.toString(),
                        icon: Icons.campaign_outlined,
                        tint: AppColors.infoLight,
                      ),
                    ),
                  ],
                )),
                const SizedBox(height: 16),
                ScrollFx(child: promotionsPlanInfo(l10n)),
                if (promotionsRemote && _vipLimit != null) ...[
                  const SizedBox(height: 12),
                  PromotionsVipLimitCard(isArabic: isArabic, vipLimit: _vipLimit, vipRunning: _vipRunning, vipWaiting: _vipWaiting),
                ],
                const SizedBox(height: 18),
                Text(
                  l10n.productPromotionRequests,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: PromotionsPromotionFilter.values
                        .map((filter) => Padding(
                              padding: const EdgeInsetsDirectional.only(end: 7),
                              child: ChoiceChip(
                                label: Text(promotionsFilterLabel(filter, l10n)),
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
                            ))
                        .toList(),
                  ),
                ),
                const SizedBox(height: 10),
                if (visibleRequests.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Text(
                      l10n.productPromotionEmpty,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                for (final request in visibleRequests) ...[
                  PromotionsPromotionRequestCard(
                    request: request,
                    isSaving: _isSaving,
                    canRequestFinanceReview: true,
                    actions: PromotionCardActions(
                      onApprove: () => _decide(
                        request,
                        ProductPromotionStatus.active,
                        l10n,
                      ),
                      onShowPaymentStatus: () => _showPaymentStatus(
                        request,
                        l10n,
                        allowApproval: false,
                      ),
                      onReject: () => _reject(request, l10n),
                      onSuspend: () => promotionsRemote
                          ? _suspendRemote(request, l10n)
                          : _decide(
                              request,
                              ProductPromotionStatus.suspended,
                              l10n,
                            ),
                      onReactivate: () => _decide(
                        request,
                        ProductPromotionStatus.active,
                        l10n,
                      ),
                      onTap: () => _showPromotionDetails(request, l10n),
                      onOffer: promotionsRemote &&
                              (request.status == ProductPromotionStatus.pending ||
                                  request.status == ProductPromotionStatus.active)
                          ? () => _offerRemote(request, l10n)
                          : null,
                      onAnswerCounter: (accept) =>
                          _answerCounter(request, accept, l10n),
                    ),
                  ),
                  const SizedBox(height: 9),
                ],
                const SizedBox(height: 8),
                Text(
                  l10n.productPromotionDisclaimer,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            )),
    );
  }

  Future<void> _reject(
    ProductPromotionRequest request,
    AppLocalizations l10n,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => PromotionsPromotionRejectDialog(l10n: l10n),
    );
    if (!mounted || reason == null) return;
    await _decide(
      request,
      ProductPromotionStatus.rejected,
      l10n,
      note: reason,
    );
  }

  Future<void> _showPromotionDetails(
    ProductPromotionRequest request,
    AppLocalizations l10n,
  ) {
    ReviewTimer.open('ad', request.adReference);
    return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheetContext) {
          final isArabic = l10n.localeName.startsWith('ar');
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: MotionIcon(Icons.inventory_2_outlined,
                      color: AppColors.ink, size: 76),
                ),
                const SizedBox(height: 14),
                Text(
                  isArabic ? request.productNameAr : request.productNameEn,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                CountText(
                    '${l10n.productSellerLabel} ${isArabic ? request.merchantNameAr : request.merchantNameEn}'),
                Text(
                    '${l10n.productPromotionPaymentStatusTitle}: ${request.adReference}'),
                Text(
                    '${l10n.productPromotionPlanInfo}: ${request.packageKey == 'premium' ? l10n.productPromotionPremiumPlan : l10n.productPromotionFeaturedPlan}'),
                Text(
                    '${l10n.productDetailsPrice}: ${request.price} ${l10n.productWalletCurrency}'),
                CountText('${request.durationDays} ${l10n.productPromotionDays}'),
                const SizedBox(height: 12),
                if (promotionsRemote) ...[
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => widget.isWasalny
                              ? WasalnyPromotedAdReviewScreen(
                                  adId: request.adReference
                                      .replaceAll(RegExp(r'[^0-9]'), ''),
                                )
                              : PromotedAdReviewScreen(
                                  adId: request.adReference
                                      .replaceFirst('AD-', ''),
                                ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.fact_check_outlined, size: 18),
                    label: Text(isArabic
                        ? 'عرض الإعلان ومراجعته'
                        : 'View and review the ad'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(l10n.productBackToReview),
                ),
              ],
            ),
          );
        },
      );
  }

  Future<void> _decide(
    ProductPromotionRequest request,
    ProductPromotionStatus status,
    AppLocalizations l10n, {
    String? note,
  }) async {
    if (_isSaving) return;
    await _decideRemote(request, status, l10n, note: note);
  }

  /// Suspends an active package: the reason is required and the wallet refund
  /// is optional (20% of the price is deducted per VIP day and 10% per featured
  /// day).
  Future<void> _suspendRemote(
    ProductPromotionRequest request,
    AppLocalizations l10n,
  ) async {
    final isArabic = l10n.localeName.startsWith('ar');
    final reasonController = TextEditingController();
    var refund = true;
    final result = await showDialog<({String reason, bool refund})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isArabic ? 'تعليق الترويج' : 'Suspend promotion'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: reasonController,
                minLines: 2,
                maxLines: 3,
                onChanged: (_) => setDialogState(() {}),
                decoration: InputDecoration(
                  labelText: isArabic ? 'سبب التعليق (إجباري)' : 'Reason (required)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: refund,
                onChanged: (v) => setDialogState(() => refund = v ?? true),
                title: Text(
                  isArabic ? 'رد المتبقي لمحفظة العميل' : 'Refund the rest to the wallet',
                  style: const TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  isArabic
                      ? 'يُخصم عن كل يوم مضى: 20% من السعر لـ VIP، و10% للمميز.'
                      : 'Each elapsed day costs 20% of the price for VIP, 10% for Featured.',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.productCancelAction),
            ),
            FilledButton(
              onPressed: reasonController.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, (
                        reason: reasonController.text.trim(),
                        refund: refund,
                      )),
              child: Text(isArabic ? 'تعليق' : 'Suspend'),
            ),
          ],
        ),
      ),
    );
    reasonController.dispose();
    if (result == null || !mounted) return;

    setState(() => _isSaving = true);
    try {
      final refunded = await sl<ProductPromotionApiDataSource>()
          .suspend(request.id, reason: result.reason, refund: result.refund);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isArabic
              ? (refunded > 0
                  ? 'تم تعليق الترويج وأُعيد ${refunded.toStringAsFixed(refunded.truncateToDouble() == refunded ? 0 : 2)} ج.م للمحفظة'
                  : 'تم تعليق الترويج')
              : (refunded > 0
                  ? 'Promotion suspended, $refunded EGP refunded'
                  : 'Promotion suspended')),
        ),
      );
      await _loadRequests();
    } catch (error) {
      if (!mounted) return;
      final text = '$error'.replaceFirst('Bad state: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
      _loadRequests();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Offers the customer a new duration and price (a pending request or an
  /// active package). The customer accepts, rejects or negotiates within 48
  /// hours.
  Future<void> _offerRemote(
    ProductPromotionRequest request,
    AppLocalizations l10n,
  ) async {
    final isArabic = l10n.localeName.startsWith('ar');
    final daysController = TextEditingController(text: '${request.durationDays}');
    final priceController = TextEditingController(text: '${request.price}');
    final noteController = TextEditingController();
    final result = await showDialog<({int days, double price, String note})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final days = int.tryParse(daysController.text.trim());
          final price =
              double.tryParse(priceController.text.trim().replaceAll(',', '.'));
          final valid = days != null &&
              days >= 1 &&
              days <= 365 &&
              price != null &&
              price >= 0;
          final diff = price == null ? null : price - request.price;
          return AlertDialog(
            title: Text(isArabic ? 'تعديل المدة والسعر' : 'Edit duration & price'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: daysController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: isArabic ? 'المدة بالأيام (1 - 365)' : 'Days (1 - 365)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: isArabic ? 'السعر الإجمالي الجديد (ج.م)' : 'New total price (EGP)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteController,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: isArabic ? 'ملاحظة للعميل (اختياري)' : 'Note to the customer (optional)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (diff != null)
                    Text(
                      diff > 0
                          ? (isArabic
                              ? 'عند الموافقة يُخصم الفرق ${diff.toStringAsFixed(2)} ج.م من محفظة العميل.'
                              : 'On acceptance ${diff.toStringAsFixed(2)} EGP is charged from the wallet.')
                          : diff < 0
                              ? (isArabic
                                  ? 'عند الموافقة يُرد الفرق ${(-diff).toStringAsFixed(2)} ج.م لمحفظة العميل.'
                                  : 'On acceptance ${(-diff).toStringAsFixed(2)} EGP is refunded to the wallet.')
                              : (isArabic ? 'نفس السعر الحالي.' : 'Same as the current price.'),
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    isArabic
                        ? 'يصل العميل إشعار، وله 3 جولات تفاوض، والعرض ينتهي بعد 48 ساعة.'
                        : 'The customer is notified, can negotiate up to 3 rounds, and the offer expires after 48 hours.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.productCancelAction),
              ),
              FilledButton(
                onPressed: !valid
                    ? null
                    : () => Navigator.pop(dialogContext, (
                          days: days,
                          price: price,
                          note: noteController.text.trim(),
                        )),
                child: Text(isArabic ? 'إرسال العرض' : 'Send offer'),
              ),
            ],
          );
        },
      ),
    );
    daysController.dispose();
    priceController.dispose();
    noteController.dispose();
    if (result == null || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await sl<ProductPromotionApiDataSource>().sendOffer(request.id,
          days: result.days, price: result.price, note: result.note);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isArabic ? 'تم إرسال العرض للعميل' : 'Offer sent to the customer')));
      await _loadRequests();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error'.replaceFirst('Bad state: ', ''))));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Accepts/rejects the customer's counter-offer. Accepting applies the
  /// duration and price and settles the difference from the wallet.
  Future<void> _answerCounter(
    ProductPromotionRequest request,
    bool accept,
    AppLocalizations l10n,
  ) async {
    final offer = request.offer;
    if (offer == null) return;
    final isArabic = l10n.localeName.startsWith('ar');
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(accept
            ? (isArabic ? 'قبول العرض المضاد' : 'Accept the counter-offer')
            : (isArabic ? 'رفض العرض المضاد' : 'Reject the counter-offer')),
        content: Text(accept
            ? (isArabic
                ? 'ستصبح الباقة ${offer.days} يوم بسعر ${offer.price} ج.م، ويُسوّى الفرق من محفظة العميل.'
                : 'The plan becomes ${offer.days} days at ${offer.price} EGP; the difference is settled via the wallet.')
            : (isArabic ? 'سيُبلَّغ العميل برفض عرضه.' : 'The customer will be told the offer was rejected.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.productCancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(accept ? (isArabic ? 'قبول' : 'Accept') : (isArabic ? 'رفض' : 'Reject')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await sl<ProductPromotionApiDataSource>().answerCounter(offer.id, accept: accept);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(accept
              ? (isArabic ? 'تم قبول العرض وتطبيق المدة والسعر' : 'Offer accepted and applied')
              : (isArabic ? 'تم رفض العرض' : 'Offer rejected'))));
      await _loadRequests();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error'.replaceFirst('Bad state: ', ''))));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// A real backend decision: approve (starts the promotion and notifies the
  /// customer) or reject with a reason.
  Future<void> _decideRemote(
    ProductPromotionRequest request,
    ProductPromotionStatus status,
    AppLocalizations l10n, {
    String? note,
  }) async {
    final isArabic = l10n.localeName.startsWith('ar');
    if (status != ProductPromotionStatus.active &&
        status != ProductPromotionStatus.rejected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isArabic
              ? 'الباك اند لا يدعم هذا الاجراء بعد'
              : 'This action is not supported by the server yet'),
        ),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      final api = sl<ProductPromotionApiDataSource>();
      if (status == ProductPromotionStatus.active) {
        await api.approve(request.id);
      } else {
        await api.reject(request.id, reason: note);
      }
      try {
        await sl<ProductSupervisorAuditRepository>().recordEntry(
          ProductSupervisorAuditEntry(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            actionKey: status == ProductPromotionStatus.active
                ? 'promotion_approved'
                : 'promotion_rejected',
            subject: promotionsTitle(request, isArabic),
            details: [
              request.adReference,
              '${request.durationDays} ${l10n.productPromotionDays}',
              if (note != null) note,
            ].join(' • '),
            occurredAt: DateTime.now(),
          ),
        );
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _requests = _requests
            .map((item) => item.id == request.id
                ? item.copyWith(status: status, decisionNote: note)
                : item)
            .toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(status == ProductPromotionStatus.active
              ? l10n.productPromotionApproved
              : l10n.productPromotionRejected),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.productAuditSaveError)),
      );
      // The request may have been reviewed by another supervisor: refresh the
      // list.
      _loadRequests();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool?> _showPaymentStatus(
    ProductPromotionRequest request,
    AppLocalizations l10n, {
    required bool allowApproval,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final isPaid = request.paymentConfirmedByFinance;
        final statusColor =
            isPaid ? AppColors.successDark : AppColors.dangerDark;
        final statusBackground =
            isPaid ? AppColors.successLight : AppColors.dangerLight;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.productPromotionPaymentStatusTitle,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: statusBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      MotionIcon(
                        isPaid ? Icons.verified_outlined : Icons.error_outline,
                        color: statusColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isPaid
                              ? l10n.productPromotionPaidByFinance
                              : l10n.productPromotionUnpaid,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isPaid
                      ? l10n.productPromotionApproveMessage(
                          promotionsTitle(request, l10n.localeName.startsWith('ar')),
                        )
                      : l10n.productPromotionUnpaidMessage,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                if (isPaid && allowApproval)
                  FilledButton(
                    onPressed: () => Navigator.pop(sheetContext, true),
                    child: Text(l10n.productPromotionConfirmApprove),
                  ),
                OutlinedButton(
                  onPressed: () => Navigator.pop(sheetContext, false),
                  child: Text(l10n.productCancelAction),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

}
