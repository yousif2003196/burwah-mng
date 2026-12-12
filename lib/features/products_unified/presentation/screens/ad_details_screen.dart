import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/admin/data/admin_ops_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/edit_ad_sheet.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/ad_decisions.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/product_ad_card.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// صفحة تفاصيل واحدة للإعلان الجديد والمستعمل.
class AdDetailsScreen extends StatefulWidget {
  const AdDetailsScreen({super.key, required this.adId});

  final int adId;

  @override
  State<AdDetailsScreen> createState() => _AdDetailsScreenState();
}

class _AdDetailsScreenState extends State<AdDetailsScreen> {
  late final _cubit = RemoteCubit<ProductAdDetails>(() => sl<ProductsUnifiedApi>().ad(widget.adId))..load();

  @override
  void initState() {
    super.initState();
    ReviewTimer.open('ad', widget.adId);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  /// بعد القرار: الصفحة بتتقفل ويرجع للقايمة.
  Future<void> _decide(Future<bool> Function() action) async {
    if (await action() && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _edit(ProductAdDetails details) async {
    if (await showEditAdSheet(context, details)) await _cubit.load();
  }

  /// المدير العام بس: حذف نهائي للمنتج (`api/Admin/products/{id}/delete`) بسبب بيوصل لصاحبه.
  Future<void> _deleteForever() async {
    final reason = await askAdminText(
      context,
      title: tr(context, 'حذف المنتج نهائيًا', 'Delete the product forever'),
      body: tr(context,
          'المنتج هيتشال من التطبيق كله ومش هيرجع. لو إعلان VIP شغال، الجزء الباقي من الباقة بيرجع لصاحبه عن طريق المالية. صاحبه هيوصله إشعار بالسبب.',
          'The product is removed from the whole app for good. A running VIP ad refunds the unused part through finance. The owner is notified with the reason.'),
      hint: tr(context, 'سبب الحذف', 'Reason'),
      confirm: tr(context, 'احذف نهائيًا', 'Delete forever'),
      minLength: 3,
      danger: true,
    );
    if (reason == null || !mounted) return;
    final result = await AdminOpsApi(sl<OpsApi>()).deleteProduct(widget.adId, reason: reason);
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<ProductAdDetails>, RemoteState<ProductAdDetails>>(
      bloc: _cubit,
      builder: (context, state) {
        final details = state is RemoteLoaded<ProductAdDetails> ? state.data : null;
        return ProductsPage(
          title: tr(context, 'إعلان #AD-${widget.adId}', 'Ad #AD-${widget.adId}'),
          subtitle: details == null ? null : adStatusStyle(context, details.ad.status).label,
          actions: [
            if (details != null)
              IconButton(
                tooltip: tr(context, 'تعديل الإعلان', 'Edit ad'),
                onPressed: () => _edit(details),
                icon: Icon(Icons.edit_outlined, color: AppColors.ink),
              ),
            if (details != null && _AdBody._isAdmin)
              IconButton(
                tooltip: tr(context, 'حذف نهائي', 'Delete forever'),
                onPressed: _deleteForever,
                icon: Icon(Icons.delete_forever_outlined, color: AppColors.danger),
              ),
          ],
          bottom: details == null ? const [] : _actions(details.ad),
          body: OpsRemoteList<ProductAdDetails>(
            cubit: _cubit,
            padding: kProductsPagePadding,
            builder: (context, d) => [_AdBody(details: d)],
          ),
        );
      },
    );
  }

  List<Widget> _actions(ProductAd ad) {
    final reject = ProductAction(
      label: tr(context, 'رفض', 'Reject'),
      tone: OpsTone.danger,
      height: 44,
      onPressed: () => _decide(() => decideAd(context, ad, AdDecision.reject)),
    );
    final hold = ProductAction(
      label: tr(context, 'تعليق', 'Hold'),
      tone: OpsTone.warning,
      height: 44,
      onPressed: () => _decide(() => decideAd(context, ad, AdDecision.suspend)),
    );
    final canHold = context.can(Permission.hold) || context.can(Permission.suspend);
    if (ad.pending) {
      return [
        if (context.can(Permission.accept))
          ProductAction(
            label: tr(context, 'قبول ونشر الإعلان', 'Approve and publish'),
            icon: Icons.check_circle_outline,
            solid: true,
            height: 48,
            onPressed: () => _decide(() => approveAd(context, ad)),
          ),
        OpsButtonRow(children: [
          ProductAction(
            label: tr(context, 'طلب تعديل', 'Ask for edits'),
            height: 44,
            onPressed: () => _decide(() => decideAd(context, ad, AdDecision.requestEdit)),
          ),
          if (canHold) hold,
          if (context.can(Permission.reject)) reject,
        ]),
      ];
    }
    return [
      OpsButtonRow(children: [
        ProductAction(
          label: tr(context, 'إعادة للمراجعة', 'Back to review'),
          icon: Icons.undo_rounded,
          height: 46,
          onPressed: () => _decide(() => restoreAd(context, ad)),
        ),
        if (ad.status == 'approved' && canHold) hold,
      ]),
    ];
  }
}

class _AdBody extends StatelessWidget {
  const _AdBody({required this.details});
  final ProductAdDetails details;

  @override
  Widget build(BuildContext context) {
    final ad = details.ad;
    final status = adStatusStyle(context, ad.status);
    final promotion = details.promotion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Gallery(images: details.images, used: ad.used),
        const SizedBox(height: 14),
        Text(
          ad.title,
          style: TextStyle(fontSize: 18, height: 1.5, fontWeight: FontWeight.w800, color: AppColors.ink),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              egp(context, ad.price),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
            if (ad.negotiable) OpsBadge(tr(context, 'قابل للتفاوض', 'Negotiable'), tone: OpsTone.info),
            OpsBadge(status.label, tone: status.tone),
            if (ad.late) OpsBadge(tr(context, 'متأخر', 'Late'), tone: OpsTone.danger),
          ],
        ),
        const SizedBox(height: 12),
        if (ad.reviewNote.isNotEmpty)
          OpsNote('${tr(context, 'آخر ملاحظة مراجعة', 'Last review note')}: ${ad.reviewNote}', tone: status.tone),
        if (promotion != null)
          OpsNote(
            tr(
              context,
              'عليه باقة ${_planName(context, promotion.plan)} مدفوعة بـ ${egp(context, promotion.amount)}. لو رفضت الإعلان المبلغ بيرجع للبائع عن طريق المالية.',
              'Paid ${_planName(context, promotion.plan)} plan (${egp(context, promotion.amount)}). Rejecting the ad refunds it through finance.',
            ),
            tone: OpsTone.warning,
          ),
        InfoGrid(items: [
          (tr(context, 'الحالة', 'Condition'), conditionLabel(context, ad.used)),
          (tr(context, 'القسم', 'Category'), [ad.category, details.subCategory].where((s) => s.isNotEmpty).join(' · ')),
          (tr(context, 'المكان', 'Location'), [ad.governorate, ad.city].where((s) => s.isNotEmpty).join(' · ')),
          (tr(context, 'اتنشر', 'Posted'), ago(context, ad.createdAt)),
          (tr(context, 'الكمية', 'Quantity'), details.quantity > 1 ? '${details.quantity}' : ''),
          for (final s in details.specs) (s.key, s.value),
        ]),
        if (details.latitude != null && details.longitude != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ProductAction(
              label: tr(context, 'افتح المكان على الخريطة', 'Open on the map'),
              icon: Icons.map_outlined,
              onPressed: () => openMap(context, details.latitude!, details.longitude!),
            ),
          ),
        OpsSectionTitle(tr(context, 'صاحب الإعلان', 'Seller'), padding: const EdgeInsets.symmetric(vertical: 8)),
        PartyCard(
          role: tr(context, 'البائع', 'Seller'),
          person: details.seller,
          onChat: () => pushPage<void>(
            context,
            AdOwnerChatScreen(adId: ad.id, adTitle: details.seller.name, subtitle: ad.title),
          ),
          // الأدمن بيشوف بيانات الناشر الكاملة من `api/Admin/users/{id}`.
          onProfile: _isAdmin && details.seller.id != null
              ? () => pushPage<void>(
                    context,
                    AdminUserDetailsScreen(userId: details.seller.id!, initialName: details.seller.name),
                  )
              : null,
        ),
        OpsSectionTitle(tr(context, 'الوصف', 'Description'), padding: const EdgeInsets.symmetric(vertical: 8)),
        OpsCard(
          child: Text(
            details.description.isEmpty ? tr(context, 'البائع مكتبش وصف', 'No description') : details.description,
            style: TextStyle(fontSize: 13.5, height: 1.8, color: AppColors.textPrimary),
          ),
        ),
        if (details.history.isNotEmpty) ...[
          OpsSectionTitle(tr(context, 'سجل القرارات', 'Decision log')),
          OpsCard(child: DecisionTimeline(entries: details.history)),
        ],
      ],
    );
  }

  static bool get _isAdmin => AuthSession.backendRole.trim().toLowerCase() == 'admin';

  String _planName(BuildContext context, String plan) =>
      plan.toUpperCase() == 'VIP' ? 'VIP' : tr(context, 'مميز', 'Featured');
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.images, required this.used});
  final List<String> images;
  final bool used;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 210,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (images.isEmpty)
              const ProductImage(url: '')
            else
              PageView.builder(
                itemCount: images.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => GestureDetector(
                  onTap: () => pushPage<void>(context, _PhotoViewer(images: images, initial: i)),
                  child: ProductImage(url: images[i]),
                ),
              ),
            PositionedDirectional(top: 10, start: 10, child: ConditionBadge(used: widget.used, large: true)),
            if (images.isNotEmpty)
              PositionedDirectional(
                bottom: 10,
                end: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    tr(context, '${_index + 1} / ${images.length} صور', '${_index + 1} / ${images.length} photos'),
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// الصورة بالحجم الكامل مع التكبير.
class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.images, required this.initial});
  final List<String> images;
  final int initial;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: PageView(
          controller: PageController(initialPage: initial),
          children: [
            for (final url in images) InteractiveViewer(child: ProductImage(url: url, fit: BoxFit.contain)),
          ],
        ),
      );
}
