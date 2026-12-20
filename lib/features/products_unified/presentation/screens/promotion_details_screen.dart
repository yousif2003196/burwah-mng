import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ad_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/product_ad_card.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/promotion_actions.dart';

/// تفاصيل طلب الترويج: الدفع، مكان VIP، والتفاوض على المدة والسعر.
class PromotionDetailsScreen extends StatefulWidget {
  const PromotionDetailsScreen({super.key, required this.request, this.ownerProfile});

  final ProductPromotionRequest request;

  /// الإدارة: زرار «ملف المعلن» بيفتح حسابه.
  final OwnerProfileBuilder? ownerProfile;

  @override
  State<PromotionDetailsScreen> createState() => _PromotionDetailsScreenState();
}

class _PromotionDetailsScreenState extends State<PromotionDetailsScreen> {
  late final _thread = RemoteCubit<OfferThread>(() => sl<ProductsUnifiedApi>().offers(widget.request.id))..load();

  ProductPromotionRequest get _request => widget.request;

  @override
  void dispose() {
    _thread.close();
    super.dispose();
  }

  Future<void> _decide(Future<bool> Function() action) async {
    if (await action() && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final r = _request;
    return ProductsPage(
      title: tr(context, 'ترويج #${r.adReference}', 'Promotion #${r.adReference}'),
      subtitle: r.isVip ? 'VIP' : tr(context, 'باقة مميز', 'Featured plan'),
      bottom: _actions(),
      body: OpsRemoteList<OfferThread>(
        cubit: _thread,
        padding: kProductsPagePadding,
        header: [_Summary(request: r), _Advertiser(request: r, profile: widget.ownerProfile)],
        builder: (context, thread) => [
          _Negotiation(thread: thread, request: r, onChanged: _thread.load),
        ],
      ),
    );
  }

  List<Widget> _actions() {
    final r = _request;
    return switch (r.status) {
      ProductPromotionStatus.pending => [
          OpsButtonRow(flex: context.can(Permission.accept) && context.can(Permission.reject) ? const [2, 1] : null, children: [
            if (context.can(Permission.accept))
              ProductAction(
                label: tr(context, 'اعتماد الترويج', 'Approve'),
                icon: Icons.check_circle_outline,
                solid: true,
                height: 48,
                onPressed: () => _decide(() => approvePromotion(context, r)),
              ),
            if (context.can(Permission.reject))
              ProductAction(
                label: tr(context, 'رفض', 'Reject'),
                tone: OpsTone.danger,
                height: 48,
                onPressed: () => _decide(() => rejectPromotion(context, r)),
              ),
          ]),
        ],
      ProductPromotionStatus.active when context.can(Permission.suspend) => [
          ProductAction(
            label: tr(context, 'تعليق الترويج', 'Suspend the promotion'),
            icon: Icons.pause_circle_outline,
            tone: OpsTone.danger,
            height: 46,
            onPressed: () => _decide(() => suspendPromotion(context, r)),
          ),
        ],
      _ => const [],
    };
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.request});
  final ProductPromotionRequest request;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final adId = r.adId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpsCard(
          padding: const EdgeInsets.all(12),
          onTap: adId == null ? null : () => pushPage<void>(context, AdDetailsScreen(adId: adId)),
          child: Row(
            children: [
              ProductThumb(url: r.adImage, size: 72),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      ConditionBadge(used: r.used),
                      PlanBadge(vip: r.isVip),
                      PromotionStatusBadge(request: r),
                    ]),
                    const SizedBox(height: 5),
                    Text(r.productNameAr, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                    if (r.adPrice != null) Text(egp(context, r.adPrice!), style: cardMetaStyle),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: faintText),
            ],
          ),
        ),
        if (r.adPendingReview && r.status == ProductPromotionStatus.pending)
          OpsNote(
            tr(context, 'الإعلان نفسه لسه تحت المراجعة: اعتماد الترويج هينشره كمان.',
                'The ad is still in review: approving also publishes it.'),
            tone: OpsTone.warning,
          ),
        InfoGrid(items: [
          (tr(context, 'المبلغ', 'Amount'), egp(context, r.amount)),
          (tr(context, 'المدة', 'Duration'), daysText(context, r.durationDays)),
          (tr(context, 'طريقة الدفع', 'Payment'), (r.paymentNote ?? '').trim()),
          (tr(context, 'اتطلب', 'Requested'), '${dateOf(r.requestedAt)} · ${ago(context, r.requestedAt)}'),
          (tr(context, 'المكان', 'Location'), [r.governorate ?? '', r.adCity].where((s) => s.isNotEmpty).join(' · ')),
          (tr(context, 'القسم', 'Category'), r.adCategory),
          (tr(context, 'ينتهي', 'Ends'), dateOf(r.endsAt)),
        ]),
        if (promotionTimingText(context, r).isNotEmpty)
          OpsNote(promotionTimingText(context, r), tone: r.adWaiting ? OpsTone.warning : OpsTone.success),
        if (r.isVip && r.vipLimitHere != null)
          OpsCard(
            padding: const EdgeInsets.all(12),
            child: VipCapacityBar(
              name: r.governorate ?? '',
              running: r.vipRunningHere ?? 0,
              limit: r.vipLimitHere!,
              waiting: r.vipWaitingHere ?? 0,
            ),
          ),
      ],
    );
  }
}

/// المعلن: صاحب الإعلان اللي طلب الترويج، وطرق الوصول له.
class _Advertiser extends StatelessWidget {
  const _Advertiser({required this.request, this.profile});
  final ProductPromotionRequest request;
  final OwnerProfileBuilder? profile;

  Future<void> _call(BuildContext context, String phone) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (ok || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: phone));
    if (context.mounted) showProductsMessage(context, tr(context, 'اتنسخ الرقم', 'Number copied'), ok: true);
  }

  @override
  Widget build(BuildContext context) {
    final r = request;
    final adId = r.adId;
    final userId = r.sellerUserId;
    final phone = r.sellerPhone;
    final openProfile = profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpsSectionTitle(tr(context, 'المعلن', 'Advertiser')),
        OpsCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.infoLight,
                    child: Icon(Icons.person_outline, color: AppColors.primaryDark),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.merchantNameAr, style: cardTitleStyle),
                        Text(
                          [
                            if (phone.isNotEmpty) phone,
                            if (userId != null) tr(context, 'حساب #$userId', 'Account #$userId'),
                            r.used ? tr(context, 'إعلان مستعمل', 'Used ad') : tr(context, 'منتج جديد', 'New product'),
                          ].join(' · '),
                          style: cardMetaStyle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OpsButtonRow(children: [
                if (phone.isNotEmpty)
                  ProductAction(
                    label: tr(context, 'اتصال', 'Call'),
                    icon: Icons.call_outlined,
                    onPressed: () => _call(context, phone),
                  ),
                if (adId != null)
                  ProductAction(
                    label: tr(context, 'محادثة', 'Chat'),
                    icon: Icons.forum_outlined,
                    onPressed: () => pushPage<void>(
                      context,
                      AdOwnerChatScreen(adId: adId, adTitle: r.merchantNameAr, subtitle: r.productNameAr),
                    ),
                  ),
                if (openProfile != null && userId != null)
                  ProductAction(
                    label: tr(context, 'ملف المعلن', 'Profile'),
                    icon: Icons.badge_outlined,
                    solid: true,
                    onPressed: () => pushPage<void>(context, openProfile(userId, r.merchantNameAr)),
                  ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}

class _Negotiation extends StatefulWidget {
  const _Negotiation({required this.thread, required this.request, required this.onChanged});

  final OfferThread thread;
  final ProductPromotionRequest request;
  final Future<void> Function() onChanged;

  @override
  State<_Negotiation> createState() => _NegotiationState();
}

class _NegotiationState extends State<_Negotiation> {
  late final _days = TextEditingController(text: '${widget.request.durationDays}');
  final _price = TextEditingController();
  bool _busy = false;

  bool get _open =>
      widget.request.status == ProductPromotionStatus.pending ||
      widget.request.status == ProductPromotionStatus.active;

  @override
  void dispose() {
    _days.dispose();
    _price.dispose();
    super.dispose();
  }

  int get _daysValue => int.tryParse(_days.text.trim()) ?? 0;
  double get _priceValue => double.tryParse(_price.text.trim()) ?? 0;

  Future<void> _run(Future<void> Function() call, String message) async {
    setState(() => _busy = true);
    final result = await promotionAction(call, message: message);
    if (!mounted) return;
    setState(() => _busy = false);
    showProductsMessage(context, result.message, ok: result.ok);
    if (!result.ok) return;
    _price.clear();
    notifyProductsChanged();
    await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final thread = widget.thread;
    final pending = thread.pending;
    final answering = pending != null && pending.fromSeller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpsSectionTitle(
          tr(context, 'التفاوض', 'Negotiation'),
          trailing: OpsBadge(tr(context, 'الجولة ${thread.countersUsed} من ${thread.maxCounters}',
              'Round ${thread.countersUsed} of ${thread.maxCounters}')),
        ),
        if (thread.offers.isEmpty)
          OpsNote(tr(context, 'لسه مفيش عروض. تقدر تعرض على البائع مدة أو سعر مختلف.',
              'No offers yet. You can propose another duration or price.')),
        for (final o in thread.offers) _OfferBubble(offer: o),
        if (_open && answering)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OpsButtonRow(children: [
              ProductAction(
                label: tr(context, 'قبول عرضه', 'Accept'),
                solid: true,
                busy: _busy,
                onPressed: () => _run(() => promotionsApi().answerCounter('${pending.id}', accept: true),
                    tr(context, 'قبلت عرض البائع', 'Offer accepted')),
              ),
              ProductAction(
                label: tr(context, 'رفض عرضه', 'Refuse'),
                tone: OpsTone.danger,
                onPressed: _busy
                    ? null
                    : () => _run(() => promotionsApi().answerCounter('${pending.id}', accept: false),
                        tr(context, 'اترفض عرض البائع', 'Offer refused')),
              ),
            ]),
          ),
        if (_open) _offerForm(),
      ],
    );
  }

  Widget _offerForm() => OpsCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: OpsField(
                    label: tr(context, 'المدة (أيام)', 'Days'),
                    controller: _days,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OpsField(
                    label: tr(context, 'السعر (ج.م)', 'Price (EGP)'),
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            ProductAction(
              label: tr(context, 'إرسال عرض جديد', 'Send a new offer'),
              icon: Icons.local_offer_outlined,
              busy: _busy,
              onPressed: _daysValue > 0 && _priceValue > 0
                  ? () => _run(
                      () => promotionsApi().sendOffer(widget.request.id, days: _daysValue, price: _priceValue),
                      tr(context, 'اتبعت العرض للبائع', 'Offer sent'))
                  : null,
            ),
          ],
        ),
      );
}

class _OfferBubble extends StatelessWidget {
  const _OfferBubble({required this.offer});
  final OfferMessage offer;

  String _status(BuildContext context) => switch (offer.status) {
        'Pending' => _remaining(context),
        'Accepted' => tr(context, 'اتقبل', 'Accepted'),
        'Rejected' => tr(context, 'اترفض', 'Refused'),
        'Expired' => tr(context, 'وقته خلص', 'Expired'),
        _ => tr(context, 'اتبدل بعرض أحدث', 'Replaced'),
      };

  String _remaining(BuildContext context) {
    final left = offer.expiresAt?.difference(DateTime.now());
    if (left == null || left.isNegative) return tr(context, 'مستني رد', 'Waiting');
    return left.inHours >= 1
        ? tr(context, 'فاضل ${left.inHours} ساعة للرد', '${left.inHours} h left')
        : tr(context, 'فاضل ${left.inMinutes} دقيقة للرد', '${left.inMinutes} min left');
  }

  @override
  Widget build(BuildContext context) {
    final mine = !offer.fromSeller;
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.76),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? AppColors.primaryDark : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: mine ? AppColors.primaryDark : AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mine ? tr(context, 'عرضك', 'Your offer') : tr(context, 'عرض البائع', 'Seller'),
              style: TextStyle(fontSize: 11, color: mine ? onDarkMuted : noteText),
            ),
            Text(
              '${egp(context, offer.price)} · ${daysText(context, offer.days)}',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: mine ? onDark : AppColors.ink),
            ),
            if (offer.note.isNotEmpty)
              Text(offer.note, style: TextStyle(fontSize: 12.5, color: mine ? onDark : AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(
              [_status(context), ago(context, offer.createdAt)].where((s) => s.isNotEmpty).join(' · '),
              style: TextStyle(fontSize: 11, color: mine ? onDarkMuted : faintText),
            ),
          ],
        ),
      ),
    );
  }
}
