import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_palette.dart';
import 'package:barwah_app/core/widgets/full_data_view.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/products/data/datasources/product_category_api_data_source.dart';
import 'package:barwah_app/features/products/data/datasources/product_escalation_store.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_head_escalation.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// صفحة مراجعة الإعلان عند مشرف المنتجات الجديدة: الصور، السعر، مكان
/// الإعلان، صاحبه، التفاصيل، وأزرار القرار ثابتة تحت.
class ProductReviewDetailsScreen extends StatefulWidget {
  final ProductReview product;
  final bool isArabic;
  final Future<void> Function(
    ProductReview product,
    ProductReviewStatus status,
  ) onSubmit;

  /// يجلب التفاصيل الكاملة (المكان والمواصفات والكمية والبائع) لتحل محل
  /// بيانات القائمة بمجرد وصولها.
  final Future<ProductReview?> Function()? loadFullDetails;

  /// طلب تعديل من المعلن بالسبب؛ يرجّع true لو اتبعت.
  final Future<bool> Function(String reason)? onRequestEdit;

  /// يحفظ تعديل المشرف (السعر، الوصف، التصنيف)؛ يرجّع true لو اتحفظ.
  final Future<bool> Function(ProductReview edited)? onSaveDetails;

  const ProductReviewDetailsScreen({
    super.key,
    required this.product,
    required this.isArabic,
    required this.onSubmit,
    this.loadFullDetails,
    this.onRequestEdit,
    this.onSaveDetails,
  });

  @override
  State<ProductReviewDetailsScreen> createState() =>
      _ProductReviewDetailsScreenState();
}

class _ProductReviewDetailsScreenState
    extends State<ProductReviewDetailsScreen> {
  ProductReview? _fullProduct;
  bool _loading = false;
  int _page = 0;
  final _pager = PageController();

  /// صفوف بتظهر في كروت مستقلة، فمش بنكررها في التفاصيل.
  static const _shownElsewhere = {
    'الموقع',
    'اسم البائع',
    'بريد البائع',
    'رقم البائع',
    'عدد الصور',
    'الحالة',
    'قابل للتفاوض',
  };

  bool get _ar => widget.isArabic;
  String _t(String ar, String en) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    _loadFullDetails();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _loadFullDetails() async {
    final load = widget.loadFullDetails;
    if (load == null) return;
    setState(() => _loading = true);
    ProductReview? full;
    try {
      full = await load();
    } catch (_) {
      full = null;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (full != null) _fullProduct = full;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final product = _fullProduct ?? widget.product;
    final title = _ar ? product.titleAr : product.titleEn;
    final merchant = _ar ? product.merchantNameAr : product.merchantNameEn;
    final isPending = product.status == ProductReviewStatus.pending;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: Text(l10n.productDetailsAppBarTitle),
        centerTitle: true,
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        leading: IconButton(
          tooltip: l10n.productBackToReview,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const MotionIcon(Icons.arrow_back_ios_new, size: 19),
        ),
        actions: [
          if (widget.onSaveDetails != null && int.tryParse(product.id) != null)
            IconButton(
              tooltip: _t('تعديل الإعلان', 'Edit ad'),
              onPressed: () => _openEditSheet(product),
              icon: const MotionIcon(Icons.edit_outlined, size: 21),
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'raw') {
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => FullDataScreen(
                      kind: FullDataKind.newAd,
                      path: 'api/SupervisorForAd/ad/${product.id}',
                      title: _t('البيانات الخام', 'Raw data'),
                    ),
                  ),
                );
              } else {
                _copy(product.reference, _t('اتنسخ رقم الإعلان', 'Copied'));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'ref',
                child: Text('${_t('نسخ رقم الإعلان', 'Copy ad no.')} ${product.reference}'),
              ),
              if (int.tryParse(product.id) != null)
                PopupMenuItem(
                  value: 'raw',
                  child: Text(_t('البيانات الخام', 'Raw data')),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        children: [
          _gallery(l10n, product),
          if (product.imageUrls.length > 1) ...[
            const SizedBox(height: 8),
            _thumbnails(product),
          ],
          const SizedBox(height: 12),
          ScrollFx(child: _headerCard(l10n, product, title)),
          const SizedBox(height: 12),
          ScrollFx(child: _placeCard(product)),
          const SizedBox(height: 12),
          ScrollFx(child: _sellerCard(product, merchant)),
          const SizedBox(height: 12),
          ScrollFx(child: _detailsCard(product)),
          if ((product.decisionNote ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            ScrollFx(child: _noteCard(product)),
          ],
          const SizedBox(height: 12),
          ScrollFx(
            child: ProductHeadEscalationCard(
              kind: isPending
                  ? ProductEscalationKind.product
                  : ProductEscalationKind.unblock,
              refId: product.reference,
              title: title,
              subject: '${_t('التاجر', 'Merchant')}: $merchant',
              isArabic: _ar,
            ),
          ),
        ],
      ),
      bottomNavigationBar: _decisionDock(l10n, product, isPending),
    );
  }

  // ---------------------------------------------------------------- الصور

  Widget _gallery(AppLocalizations l10n, ProductReview product) {
    final urls = product.imageUrls;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 240,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: AppColors.surfaceHighlight),
            if (urls.isEmpty)
              Center(
                child: MotionIcon(Icons.image_not_supported_outlined,
                    size: 54, color: AppColors.textMuted),
              )
            else
              PageView.builder(
                controller: _pager,
                itemCount: urls.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => _openImage(urls, i),
                  child: Image.network(
                    urls[i],
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: MotionIcon(Icons.broken_image_outlined,
                          size: 44, color: AppColors.textMuted),
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              top: 10,
              start: 10,
              child: _pill(product.condition == ProductCondition.used
                  ? l10n.productConditionUsed
                  : l10n.productConditionNew),
            ),
            if (product.isPromoted)
              PositionedDirectional(
                top: 10,
                end: 10,
                child: _pill(
                  product.promotionPlan.toLowerCase() == 'vip'
                      ? 'VIP'
                      : _t('مميز', 'Featured'),
                  color: AppColors.warningDark,
                ),
              ),
            if (urls.length > 1)
              PositionedDirectional(
                bottom: 10,
                start: 10,
                child: _pill('${_page + 1} / ${urls.length}'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _thumbnails(ProductReview product) {
    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: product.imageUrls.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) => GestureDetector(
          onTap: () => _pager.animateToPage(i,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut),
          child: Container(
            width: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: i == _page ? AppColors.primaryDark : Colors.transparent,
                width: 2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                product.imageUrls[i],
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    ColoredBox(color: AppColors.surfaceHighlight),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openImage(List<String> urls, int index) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: PageView.builder(
            controller: PageController(initialPage: index),
            itemCount: urls.length,
            itemBuilder: (_, i) => InteractiveViewer(
              child: Center(child: Image.network(urls[i])),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color ?? AppPalette.overlayDD102A48,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ---------------------------------------------------------- العنوان والسعر

  Widget _headerCard(
      AppLocalizations l10n, ProductReview product, String title) {
    final price = _ar ? product.priceAr : product.priceEn;
    final negotiable = product.details
        .where((e) => e.key == 'قابل للتفاوض')
        .map((e) => e.value)
        .firstOrNull;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip(_statusLabel(product.status, l10n), strong: true),
              if (product.editRequested)
                _chip(_t('مستني تعديل المعلن', 'Waiting for seller edit'),
                    warning: true),
              _chip(_ago(product.receivedMinutesAgo)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  price,
                  style: TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (negotiable == 'نعم') _chip(_t('قابل للتفاوض', 'Negotiable')),
            ],
          ),
          if ((product.categoryName ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              product.categoryName!,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  String _ago(int minutes) {
    if (minutes < 1) return _t('دلوقتي', 'Just now');
    if (minutes < 60) return _t('من $minutes دقيقة', '$minutes min ago');
    final hours = minutes ~/ 60;
    if (hours < 24) return _t('من $hours ساعة', '$hours h ago');
    return _t('من ${hours ~/ 24} يوم', '${hours ~/ 24} d ago');
  }

  // ------------------------------------------------------------ مكان الإعلان

  Widget _placeCard(ProductReview product) {
    final extra = product.extra;
    final place = extra?.place ?? '';
    final hasPoint = extra?.hasPoint ?? false;

    Widget body;
    if (extra == null && _loading) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(_t('جاري تحميل المكان…', 'Loading place…'),
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
      );
    } else if (extra == null) {
      body = Row(
        children: [
          Expanded(
            child: Text(
              _t('تعذر تحميل مكان الإعلان.', 'Could not load the place.'),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: _loadFullDetails,
            child: Text(_t('إعادة المحاولة', 'Retry')),
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            place.isEmpty ? _t('المعلن ماحددش مكان', 'No place set') : place,
            style: TextStyle(
              color: place.isEmpty ? AppColors.textSecondary : AppColors.ink,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (hasPoint) ...[
            const SizedBox(height: 10),
            _mapTile(extra),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                _coords(extra),
                textAlign: _ar ? TextAlign.right : TextAlign.left,
                style:
                    TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
              ),
            ),
          ],
          if (hasPoint || place.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openMaps(extra),
                    icon: const MotionIcon(Icons.map_outlined, size: 18),
                    label: Text(_t('فتح في الخرائط', 'Open in maps')),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                    ),
                  ),
                ),
                if (hasPoint) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _copy(_coords(extra),
                          _t('اتنسخت الإحداثيات', 'Coordinates copied')),
                      icon: const MotionIcon(Icons.copy_rounded, size: 17),
                      label: Text(_t('نسخ الإحداثيات', 'Copy')),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44)),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            hasPoint
                ? _t(
                    'المحافظة والمدينة اختارهم المعلن وهو بينشئ الإعلان، والنقطة من موقعه على الخريطة.',
                    'The seller picked the governorate and city when posting; the pin is their map location.')
                : _t(
                    'المحافظة والمدينة اختارهم المعلن وهو بينشئ الإعلان. الإعلان ملوش نقطة على الخريطة.',
                    'The seller picked the governorate and city when posting. No map pin was sent.'),
            style: TextStyle(
                color: AppColors.textSecondary, fontSize: 12, height: 1.45),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryDark, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(_t('مكان الإعلان', 'Ad location'),
              Icons.location_on_outlined),
          const SizedBox(height: 8),
          body,
        ],
      ),
    );
  }

  Widget _mapTile(ProductAdExtra extra) {
    return Material(
      color: AppColors.surfaceHighlight,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openMaps(extra),
        child: SizedBox(
          height: 110,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _MiniMapPainter(AppColors.surface)),
              Center(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryDark.withValues(alpha: 0.14),
                  ),
                  child: MotionIcon(Icons.location_on,
                      color: AppColors.primaryDark, size: 34),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _coords(ProductAdExtra extra) =>
      '${extra.latitude!.toStringAsFixed(5)}, ${extra.longitude!.toStringAsFixed(5)}';

  Future<void> _openMaps(ProductAdExtra extra) async {
    final query = extra.hasPoint
        ? '${extra.latitude},${extra.longitude}'
        : '${extra.city ?? ''} ${extra.governorate ?? ''}'.trim();
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    await _launch(uri);
  }

  // -------------------------------------------------------------- صاحب الإعلان

  Widget _sellerCard(ProductReview product, String merchant) {
    final extra = product.extra;
    final phone = extra?.sellerPhone;
    final email = product.sellerEmail;
    final sellerPlace = extra?.sellerPlace ?? '';
    final canChat = AuthSession.isSignedIn && int.tryParse(product.id) != null;
    final joined = extra?.sellerJoinedAt;
    final rating = extra?.sellerRating ?? 0;
    final meta = <String>[
      if (joined != null)
        _t('عضو من ${joined.month}/${joined.year}',
            'Member since ${joined.month}/${joined.year}'),
      if (rating > 0)
        _t('تقييم ${rating.toStringAsFixed(1)}',
            'Rating ${rating.toStringAsFixed(1)}'),
    ];
    final words = merchant.trim().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    final initials = words.isEmpty
        ? '؟'
        : words.take(2).map((w) => w.characters.first).join(' ');
    final hasPhone = (phone ?? '').isNotEmpty;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(_t('صاحب الإعلان', 'Seller'), Icons.person_outline),
          const SizedBox(height: 10),
          Row(
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: AppColors.surfaceHighlight,
                foregroundImage: (extra?.sellerImageUrl ?? '').isEmpty
                    ? null
                    : NetworkImage(extra!.sellerImageUrl!),
                child: Text(
                  initials,
                  style: TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          merchant,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (extra?.sellerVerified ?? false)
                          _chip(_t('موثّق', 'Verified'), strong: true),
                      ],
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta.join(' • '),
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasPhone)
            _infoRow(Icons.phone_outlined, _t('الموبايل', 'Phone'), phone!,
                ltr: true),
          if ((email ?? '').isNotEmpty)
            _infoRow(Icons.alternate_email, _t('البريد', 'Email'), email!,
                ltr: true),
          if (sellerPlace.isNotEmpty)
            _infoRow(Icons.home_outlined, _t('عنوان الحساب', 'Account address'),
                sellerPlace),
          if (extra == null && _loading)
            Text(_t('جاري تحميل بيانات البائع…', 'Loading seller…'),
                style:
                    TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
          if (hasPhone || canChat) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (hasPhone) ...[
                  Expanded(
                    child: _actionButton(
                        Icons.call_outlined,
                        _t('اتصال', 'Call'),
                        () => _launch(Uri(scheme: 'tel', path: phone))),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _actionButton(
                        Icons.chat_outlined,
                        _t('واتساب', 'WhatsApp'),
                        () => _launch(
                            Uri.parse('https://wa.me/${_waNumber(phone!)}'))),
                  ),
                ],
                if (canChat) ...[
                  if (hasPhone) const SizedBox(width: 6),
                  Expanded(
                    child: _actionButton(
                      Icons.forum_outlined,
                      _t('محادثة', 'Chat'),
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AdOwnerChatScreen(
                            adId: int.parse(product.id),
                            adTitle: product.titleAr,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _waNumber(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = '2$digits';
    return digits;
  }

  Widget _infoRow(IconData icon, String label, String value,
      {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MotionIcon(icon, size: 17, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            child: Text(label,
                style:
                    TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ),
          Expanded(
            child: SelectableText(
              value,
              textDirection: ltr ? TextDirection.ltr : null,
              textAlign: ltr && _ar ? TextAlign.right : TextAlign.start,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(IconData icon, String label, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: MotionIcon(icon, size: 17),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
    );
  }

  // ---------------------------------------------------------------- التفاصيل

  Widget _detailsCard(ProductReview product) {
    final rows = product.details
        .where((e) => !_shownElsewhere.contains(e.key))
        .toList();
    final plan = product.promotionPlan;
    final days = product.extra?.promotionDays;
    final description = _ar ? product.descriptionAr : product.descriptionEn;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(_t('تفاصيل الإعلان', 'Ad details'),
              Icons.description_outlined),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (_, box) {
              final width = (box.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _tile(
                      width,
                      _t('الخطة', 'Plan'),
                      days != null && days > 0 && product.isPromoted
                          ? '$plan • ${_t('$days يوم', '$days days')}'
                          : plan),
                  for (final row in rows) _tile(width, row.key, row.value),
                ],
              );
            },
          ),
          if (description.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_t('الوصف', 'Description'),
                style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
            const SizedBox(height: 4),
            SelectableText(
              description,
              style:
                  TextStyle(color: AppColors.ink, fontSize: 14, height: 1.55),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tile(double width, String label, String value) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          Text(
            value,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _noteCard(ProductReview product) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(
              _t('آخر ملاحظة مراجعة', 'Last review note'), Icons.history),
          const SizedBox(height: 8),
          Text(
            product.decisionNote!,
            style:
                TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ القرار

  Widget _decisionDock(
      AppLocalizations l10n, ProductReview product, bool isPending) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: isPending
              ? [
                  Row(
                    children: [
                      if (context.can(Permission.reject)) Expanded(
                        child: _dockButton(
                          l10n.productRejectAction,
                          Icons.cancel_outlined,
                          AppColors.dangerDark,
                          AppColors.dangerBorder,
                          () => widget.onSubmit(
                              product, ProductReviewStatus.rejected),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (context.can(Permission.suspend)) Expanded(
                        child: _dockButton(
                          l10n.productSuspendAction,
                          Icons.pause_circle_outline,
                          AppColors.warningDark,
                          AppColors.warningBorder,
                          () => widget.onSubmit(
                              product, ProductReviewStatus.suspended),
                        ),
                      ),
                      if (widget.onRequestEdit != null && context.can(Permission.hold)) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: _dockButton(
                            _t('طلب تعديل', 'Ask edit'),
                            Icons.edit_note_outlined,
                            AppColors.ink,
                            AppColors.surfaceLight,
                            _requestEdit,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (context.can(Permission.accept))
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () => widget.onSubmit(
                          product, ProductReviewStatus.approved),
                      icon:
                          const MotionIcon(Icons.verified_outlined, size: 20),
                      label: Text(l10n.productApproveAndPublishNow),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ]
              : [
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: () => widget.onSubmit(
                          product, ProductReviewStatus.pending),
                      icon: const MotionIcon(Icons.restart_alt),
                      label: Text(_t('إعادة للمراجعة', 'Return to review')),
                    ),
                  ),
                ],
        ),
      ),
    );
  }

  Widget _dockButton(String label, IconData icon, Color foreground,
      Color background, VoidCallback onTap) {
    return SizedBox(
      height: 44,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: MotionIcon(icon, size: 17),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          foregroundColor: foreground,
          backgroundColor: background,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Future<void> _requestEdit() async {
    final send = widget.onRequestEdit;
    if (send == null) return;
    final controller = TextEditingController();
    String? error;
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: Text(_t('طلب تعديل من المعلن', 'Ask the seller to edit')),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: 300,
            decoration: InputDecoration(
              hintText: _t('إيه المطلوب يتعدل؟ (الصور، السعر، الوصف...)',
                  'What should be changed?'),
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.length < 3) {
                  setDialogState(
                      () => error = _t('اكتب المطلوب تعديله', 'Required'));
                  return;
                }
                Navigator.pop(dialogContext, text);
              },
              child: Text(_t('إرسال', 'Send')),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;
    final sent = await send(reason);
    if (sent && mounted) Navigator.of(context).maybePop();
  }

  // ------------------------------------------------------------ تعديل المشرف

  Future<void> _openEditSheet(ProductReview product) async {
    final save = widget.onSaveDetails;
    if (save == null) return;
    final categories = sl<ProductCategoryApiDataSource>();
    if (categories.items.isEmpty) {
      try {
        await categories.load();
      } catch (_) {}
    }
    if (!mounted) return;
    final edited = await showModalBottomSheet<ProductReview>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _EditAdSheet(
        product: product,
        isArabic: _ar,
        categories: categories.items,
        onSave: save,
      ),
    );
    if (edited != null && mounted) setState(() => _fullProduct = edited);
  }

  // ---------------------------------------------------------------- مساعدات

  Future<void> _launch(Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      messenger.showSnackBar(SnackBar(
          content:
              Text(_t('مفيش تطبيق يفتح الرابط ده', 'No app to open this'))));
    }
  }

  void _copy(String text, String done) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        MotionIcon(icon, size: 19, color: AppColors.primaryDark),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, {bool strong = false, bool warning = false}) {
    final fg = warning
        ? AppColors.warningDark
        : strong
            ? AppColors.primaryDark
            : AppColors.textSecondary;
    final bg = warning
        ? AppColors.warningBorder
        : strong
            ? AppColors.surfaceHighlight
            : AppColors.surfaceLight;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style:
            TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  String _statusLabel(ProductReviewStatus status, AppLocalizations l10n) =>
      switch (status) {
        ProductReviewStatus.pending => l10n.productReviewSessionInProgress,
        ProductReviewStatus.approved => l10n.productStatusApproved,
        ProductReviewStatus.hidden => l10n.productStatusHidden,
        ProductReviewStatus.rejected => l10n.productStatusRejected,
        ProductReviewStatus.suspended => l10n.productStatusSuspended,
      };
}

/// لوحة تعديل المشرف: السعر والوصف والتصنيف (اللي السيرفر بيقبل تعديله).
class _EditAdSheet extends StatefulWidget {
  final ProductReview product;
  final bool isArabic;
  final List<ProductCategoryOption> categories;
  final Future<bool> Function(ProductReview edited) onSave;

  const _EditAdSheet({
    required this.product,
    required this.isArabic,
    required this.categories,
    required this.onSave,
  });

  @override
  State<_EditAdSheet> createState() => _EditAdSheetState();
}

class _EditAdSheetState extends State<_EditAdSheet> {
  late final TextEditingController _price;
  late final TextEditingController _description;
  int? _categoryId;
  bool _saving = false;
  String? _error;

  String _t(String ar, String en) => widget.isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _price = TextEditingController(
        text: _latinDigits(widget.isArabic ? p.priceAr : p.priceEn));
    _description = TextEditingController(
        text: widget.isArabic ? p.descriptionAr : p.descriptionEn);
    _categoryId = p.categoryId;
  }

  @override
  void dispose() {
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  /// "١٢٬٥٠٠ ج.م" → "12500"
  static String _latinDigits(String text) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final index = arabic.indexOf(char);
      if (index >= 0) {
        buffer.write(index);
      } else if (char == '٫' || char == '.') {
        buffer.write('.');
      } else if (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57) {
        buffer.write(char);
      }
    }
    return buffer.toString();
  }

  Future<void> _save() async {
    final price = double.tryParse(_latinDigits(_price.text.trim()));
    final description = _description.text.trim();
    if (price == null || price <= 0) {
      setState(() => _error = _t('اكتب سعر صحيح', 'Enter a valid price'));
      return;
    }
    if (description.isEmpty) {
      setState(() => _error = _t('الوصف مطلوب', 'Description is required'));
      return;
    }
    final text = price == price.roundToDouble()
        ? price.toStringAsFixed(0)
        : price.toString();
    final category = widget.categories
        .where((c) => c.id == _categoryId)
        .firstOrNull;
    final p = widget.product;
    final edited = p.copyWith(
      priceAr: '$text ج.م',
      priceEn: 'EGP $text',
      descriptionAr: description,
      descriptionEn: description,
      categoryId: _categoryId,
      categoryName:
          category != null && _categoryId != p.categoryId ? category.name : null,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await widget.onSave(edited);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(edited);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.categories;
    final hasCategory =
        categories.isNotEmpty && widget.product.categoryId != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t('تعديل الإعلان', 'Edit ad'),
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _price,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _t('السعر', 'Price'),
                suffixText: _t('ج.م', 'EGP'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (hasCategory) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: categories.any((c) => c.id == _categoryId)
                    ? _categoryId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _t('التصنيف', 'Category'),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (value) => setState(() => _categoryId = value),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: _t('الوصف', 'Description'),
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!,
                    style: TextStyle(color: AppColors.dangerDark, fontSize: 13)),
              ),
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                ),
                child: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_t('حفظ التعديل', 'Save changes')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// خريطة مرسومة بسيطة (شوارع ونهر) خلف دبوس الإعلان؛ الضغط عليها بيفتح
/// الخرائط الحقيقية.
class _MiniMapPainter extends CustomPainter {
  final Color road;
  const _MiniMapPainter(this.road);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final river = Paint()
      ..color = const Color(0xFF9FC6B6)
      ..strokeWidth = 9
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .72)
        ..quadraticBezierTo(w * .25, h * .5, w * .5, h * .64)
        ..quadraticBezierTo(w * .75, h * .78, w, h * .5),
      river,
    );
    final main = Paint()
      ..color = road
      ..strokeWidth = 6;
    final small = Paint()
      ..color = road
      ..strokeWidth = 3;
    canvas.drawLine(Offset(w * .16, 0), Offset(w * .3, h), main);
    canvas.drawLine(Offset(w * .7, 0), Offset(w * .62, h), main);
    canvas.drawLine(Offset(0, h * .26), Offset(w, h * .34), main);
    canvas.drawLine(Offset(w * .4, 0), Offset(w * .45, h), small);
    canvas.drawLine(Offset(w * .85, 0), Offset(w * .93, h), small);
  }

  @override
  bool shouldRepaint(covariant _MiniMapPainter old) => old.road != road;
}
