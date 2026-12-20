import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/paged_cubit.dart';

/// الفلتر الموحد فوق كل قايمة: الكل / جديد / مستعمل.
enum ConditionFilter {
  all('all'),
  fresh('new'),
  used('used');

  const ConditionFilter(this.key);
  final String key;

  bool matches(bool isUsed) => switch (this) {
        all => true,
        fresh => !isUsed,
        used => isUsed,
      };
}

bool isUsedCondition(Object? value) => '${value ?? ''}'.toLowerCase() == 'used';

/// رقم مقسوم جديد / مستعمل.
class SplitCount {
  final int all;
  final int fresh;
  final int used;
  const SplitCount({this.all = 0, this.fresh = 0, this.used = 0});

  factory SplitCount.fromJson(Map<String, dynamic> j) =>
      SplitCount(all: j.integer('all'), fresh: j.integer('new'), used: j.integer('used'));

  factory SplitCount.of(Iterable<bool> usedFlags) {
    final used = usedFlags.where((u) => u).length;
    return SplitCount(all: usedFlags.length, fresh: usedFlags.length - used, used: used);
  }
}

class ProductsStats {
  final SplitCount pending;
  final int late;
  final int approvedToday;
  final double? approvalRateToday;
  final int reviewBadge;
  final int promotionsBadge;
  final int purchasesBadge;
  final int complaintsBadge;

  const ProductsStats({
    this.pending = const SplitCount(),
    this.late = 0,
    this.approvedToday = 0,
    this.approvalRateToday,
    this.reviewBadge = 0,
    this.promotionsBadge = 0,
    this.purchasesBadge = 0,
    this.complaintsBadge = 0,
  });

  factory ProductsStats.fromJson(Map<String, dynamic> j) {
    final badges = j.obj('badges');
    return ProductsStats(
      pending: SplitCount.fromJson(j.obj('pending')),
      late: j.integer('late'),
      approvedToday: j.integer('approvedToday'),
      approvalRateToday: j.dblOrNull('approvalRateToday'),
      reviewBadge: badges.integer('review'),
      promotionsBadge: badges.integer('promotions'),
      purchasesBadge: badges.integer('purchases'),
      complaintsBadge: badges.integer('complaints'),
    );
  }
}

/// حالة الإعلان زي ما السيرفر بيرجعها: pending / edit / approved / rejected / suspended.
class ProductAd {
  final int id;
  final String title;
  final double price;
  final bool negotiable;
  final bool used;
  final String status;
  final String reviewNote;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final String city;
  final String governorate;
  final String category;
  final String sellerName;
  final String imageUrl;
  final int imageCount;
  final String promotionPlan;
  final bool late;

  const ProductAd({
    required this.id,
    required this.title,
    required this.price,
    required this.used,
    this.negotiable = false,
    this.status = 'pending',
    this.reviewNote = '',
    this.createdAt,
    this.reviewedAt,
    this.city = '',
    this.governorate = '',
    this.category = '',
    this.sellerName = '',
    this.imageUrl = '',
    this.imageCount = 0,
    this.promotionPlan = 'Free',
    this.late = false,
  });

  String get number => 'AD-$id';
  bool get pending => status == 'pending';

  factory ProductAd.fromJson(Map<String, dynamic> j) => ProductAd(
        id: j.integer('id'),
        title: j.str('title'),
        price: j.dbl('price'),
        negotiable: j.flag('isNegotiable'),
        used: isUsedCondition(j['condition']),
        status: j.str('status', 'pending'),
        reviewNote: j.str('reviewNote'),
        createdAt: j.date('createdAt'),
        reviewedAt: j.date('reviewedAt'),
        city: j.str('city'),
        governorate: j.str('governorate'),
        category: j.str('categoryName'),
        sellerName: j.str('sellerName'),
        imageUrl: j.str('imageUrl'),
        imageCount: j.integer('imageCount'),
        promotionPlan: j.str('promotionPlan', 'Free'),
        late: j.flag('late'),
      );
}

typedef NamedCount = ({int id, String name, int count});

class AdsPage implements PageData<AdsPage> {
  final List<ProductAd> items;
  @override
  final int total;
  final SplitCount conditions;
  final Map<String, int> statuses;
  final List<NamedCount> categories;

  const AdsPage({
    this.items = const [],
    this.total = 0,
    this.conditions = const SplitCount(),
    this.statuses = const {},
    this.categories = const [],
  });

  factory AdsPage.fromJson(Map<String, dynamic> j) => AdsPage(
        items: j.objs('items').map(ProductAd.fromJson).toList(),
        total: j.integer('total'),
        conditions: SplitCount.fromJson(j.obj('conditionCounts')),
        statuses: _counts(j.obj('statusCounts')),
        categories: [
          for (final c in j.objs('categories')) (id: c.integer('id'), name: c.str('name'), count: c.integer('count')),
        ],
      );

  @override
  int get loaded => items.length;

  @override
  AdsPage append(AdsPage next) => AdsPage(
        items: [...items, ...next.items],
        total: next.total,
        conditions: next.conditions,
        statuses: next.statuses,
        categories: next.categories,
      );
}

Map<String, int> _counts(Map<String, dynamic> j) => {for (final k in j.keys) k: j.integer(k)};

class ProductPerson {
  final int? id;
  final String name;
  final String phone;
  final String imageUrl;
  final double rating;
  final bool verified;
  final bool frozen;

  const ProductPerson({
    this.id,
    this.name = '',
    this.phone = '',
    this.imageUrl = '',
    this.rating = 0,
    this.verified = false,
    this.frozen = false,
  });

  factory ProductPerson.fromJson(Map<String, dynamic> j) => ProductPerson(
        id: j.intOrNull('id'),
        name: j.str('name', j.str('fullName')),
        phone: j.str('phone', j.str('phoneNumber')),
        imageUrl: j.str('imageUrl'),
        rating: j.dbl('rating'),
        verified: j.flag('isVerified'),
        frozen: j.flag('isFrozen'),
      );
}

class ProductAdDetails {
  final ProductAd ad;
  final String description;
  final double? latitude;
  final double? longitude;
  final int quantity;
  final int categoryId;
  final int subCategoryId;
  final String subCategory;
  final List<String> images;
  final List<({String key, String value})> specs;
  final ProductPerson seller;

  /// باقة مدفوعة (معلّقة أو شغالة) فلوسها بترجع لو الإعلان اترفض.
  final ({String plan, double amount, String status})? promotion;
  final List<DecisionEntry> history;

  const ProductAdDetails({
    required this.ad,
    this.description = '',
    this.latitude,
    this.longitude,
    this.quantity = 0,
    this.categoryId = 0,
    this.subCategoryId = 0,
    this.subCategory = '',
    this.images = const [],
    this.specs = const [],
    this.seller = const ProductPerson(),
    this.promotion,
    this.history = const [],
  });

  factory ProductAdDetails.fromJson(Map<String, dynamic> j) {
    final promotion = j.objOrNull('promotion');
    return ProductAdDetails(
      ad: ProductAd.fromJson(j),
      description: j.str('description'),
      latitude: j.dblOrNull('latitude'),
      longitude: j.dblOrNull('longitude'),
      quantity: j.integer('quantity'),
      categoryId: j.integer('categoryId'),
      subCategoryId: j.integer('subCategoryId'),
      subCategory: j.str('subCategoryName'),
      images: j.strs('images'),
      specs: [for (final s in j.objs('specifications')) (key: s.str('key'), value: s.str('value'))],
      seller: ProductPerson.fromJson(j.obj('seller')),
      promotion: promotion == null
          ? null
          : (plan: promotion.str('plan'), amount: promotion.dbl('amount'), status: promotion.str('status')),
      history: j.objs('history').map(DecisionEntry.fromJson).toList(),
    );
  }
}

/// سطر في سجل قرارات أو متابعة.
class DecisionEntry {
  final String label;
  final String note;
  final String by;
  final DateTime? at;
  const DecisionEntry({required this.label, this.note = '', this.by = '', this.at});

  factory DecisionEntry.fromJson(Map<String, dynamic> j) =>
      DecisionEntry(label: j.str('label'), note: j.str('note', j.str('reason')), by: j.str('by'), at: j.date('at'));
}

class ProductComplaint {
  /// ticket أو auction.
  final String type;
  final int id;
  final String number;

  /// customer / dispute / auction.
  final String kind;
  final bool used;

  /// new / follow_up / waiting_customer / escalated / resolved.
  final String state;
  final bool late;
  final String title;
  final String description;
  final DateTime? createdAt;
  final int? adId;
  final int? orderId;
  final int? ticketId;
  final String itemTitle;
  final double? itemPrice;
  final String itemImage;
  final ProductPerson buyer;
  final ProductPerson seller;
  final String resolution;
  final EscalationState? escalation;

  const ProductComplaint({
    required this.type,
    required this.id,
    required this.number,
    this.kind = 'customer',
    this.used = false,
    this.state = 'new',
    this.late = false,
    this.title = '',
    this.description = '',
    this.createdAt,
    this.adId,
    this.orderId,
    this.ticketId,
    this.itemTitle = '',
    this.itemPrice,
    this.itemImage = '',
    this.buyer = const ProductPerson(),
    this.seller = const ProductPerson(),
    this.resolution = '',
    this.escalation,
  });

  bool get isAuction => type == 'auction';

  /// المشرف يقدر ياخد خطوة (مش متقفلة ومش عند مدير الحركة).
  bool get actionable => state != 'resolved' && state != 'escalated';

  factory ProductComplaint.fromJson(Map<String, dynamic> j) {
    final escalation = j.objOrNull('escalation');
    return ProductComplaint(
      type: j.str('type', 'ticket'),
      id: j.integer('id'),
      number: j.str('number'),
      kind: j.str('kind', 'customer'),
      used: isUsedCondition(j['condition']),
      state: j.str('state', 'new'),
      late: j.flag('late'),
      title: j.str('title'),
      description: j.str('description'),
      createdAt: j.date('createdAt'),
      adId: j.intOrNull('adId'),
      orderId: j.intOrNull('orderId'),
      ticketId: j.intOrNull('ticketId'),
      itemTitle: j.str('itemTitle'),
      itemPrice: j.dblOrNull('itemPrice'),
      itemImage: j.str('itemImage'),
      buyer: ProductPerson.fromJson(j.obj('buyer')),
      seller: ProductPerson.fromJson(j.obj('seller')),
      resolution: j.str('resolution'),
      escalation: escalation == null ? null : EscalationState.fromJson(escalation),
    );
  }
}

class EscalationState {
  final String reason;

  /// pending / resolved / returned / admin.
  final String status;
  final bool atManager;
  final String note;
  final DateTime? createdAt;
  final DateTime? decidedAt;

  const EscalationState({
    this.reason = '',
    this.status = 'pending',
    this.atManager = false,
    this.note = '',
    this.createdAt,
    this.decidedAt,
  });

  factory EscalationState.fromJson(Map<String, dynamic> j) => EscalationState(
        reason: j.str('reason'),
        status: j.str('status', 'pending'),
        atManager: j.flag('atManager'),
        note: j.str('note'),
        createdAt: j.date('createdAt'),
        decidedAt: j.date('decidedAt'),
      );
}

class ComplaintsPage implements PageData<ComplaintsPage> {
  final List<ProductComplaint> items;
  @override
  final int total;
  final SplitCount conditions;
  final Map<String, int> states;
  final Map<String, int> kinds;

  const ComplaintsPage({
    this.items = const [],
    this.total = 0,
    this.conditions = const SplitCount(),
    this.states = const {},
    this.kinds = const {},
  });

  factory ComplaintsPage.fromJson(Map<String, dynamic> j) => ComplaintsPage(
        items: j.objs('items').map(ProductComplaint.fromJson).toList(),
        total: j.integer('total'),
        conditions: SplitCount.fromJson(j.obj('conditionCounts')),
        states: _counts(j.obj('stateCounts')),
        kinds: _counts(j.obj('kindCounts')),
      );

  @override
  int get loaded => items.length;

  @override
  ComplaintsPage append(ComplaintsPage next) => ComplaintsPage(
        items: [...items, ...next.items],
        total: next.total,
        conditions: next.conditions,
        states: next.states,
        kinds: next.kinds,
      );
}

typedef SaleMessage = ({bool fromSeller, String name, String text, String imageUrl, DateTime? at});

class ComplaintDetails {
  final ProductComplaint complaint;
  final List<DecisionEntry> timeline;
  final bool hasSaleChat;
  final List<SaleMessage> saleMessages;

  /// How the order was paid (empty when the complaint is not on an order).
  final String paymentLabel;
  final String paymentNote;

  /// Paid between buyer and seller outside the platform: no wallet refund.
  final bool paidOutside;

  const ComplaintDetails({
    required this.complaint,
    this.timeline = const [],
    this.hasSaleChat = false,
    this.saleMessages = const [],
    this.paymentLabel = '',
    this.paymentNote = '',
    this.paidOutside = false,
  });

  factory ComplaintDetails.fromJson(Map<String, dynamic> j) => ComplaintDetails(
        complaint: ProductComplaint.fromJson(j.obj('complaint')),
        timeline: j.objs('timeline').map(DecisionEntry.fromJson).toList(),
        hasSaleChat: j.flag('hasSaleChat'),
        paymentLabel: j.obj('payment').str('label'),
        paymentNote: j.obj('payment').str('note'),
        paidOutside: j.obj('payment').flag('paidOutside'),
        saleMessages: [
          for (final m in j.objs('saleMessages'))
            (
              fromSeller: m.str('from') == 'seller',
              name: m.str('fromName'),
              text: m.str('text'),
              imageUrl: m.str('imageUrl'),
              at: m.date('at'),
            ),
        ],
      );
}

/// طلب شراء (وصلني) على منتج مستعمل.
class PurchaseRequest {
  final int id;
  final int adId;
  final String title;
  final double price;
  final double? agreedPrice;
  final String imageUrl;

  /// حالة المنتج (جديد/مستعمل) للشارة بس: الاتنين بيمشوا بنظام وصلني.
  final bool used;

  /// under_review / approved / rejected / frozen.
  final String status;
  final String reason;
  final String buyerNote;
  final int? conversationId;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final ProductPerson buyer;
  final ProductPerson seller;

  const PurchaseRequest({
    required this.id,
    this.adId = 0,
    this.title = '',
    this.price = 0,
    this.agreedPrice,
    this.imageUrl = '',
    this.used = true,
    this.status = 'under_review',
    this.reason = '',
    this.buyerNote = '',
    this.conversationId,
    this.createdAt,
    this.reviewedAt,
    this.buyer = const ProductPerson(),
    this.seller = const ProductPerson(),
  });

  String get number => 'REQ-$id';
  bool get underReview => status == 'under_review';

  /// السيرفر بيرجع الحالة underReview / under_review حسب المكان.
  static String statusKey(String raw) {
    final key = raw.replaceAll('_', '').toLowerCase();
    return switch (key) {
      'approved' || 'rejected' || 'frozen' => key,
      _ => 'under_review',
    };
  }

  /// سيرفر قديم مبيبعتش الحالة: كانت طلبات الشراء كلها مستعمل.
  static bool _usedOf(Object? condition) =>
      '${condition ?? ''}'.trim().isEmpty || isUsedCondition(condition);

  factory PurchaseRequest.fromJson(Map<String, dynamic> j) => PurchaseRequest(
        id: j.integer('id'),
        adId: j.integer('adId'),
        title: j.str('adTitle'),
        price: j.dbl('adPrice'),
        agreedPrice: j.dblOrNull('agreedPrice'),
        imageUrl: j.str('imageUrl'),
        used: _usedOf(j['condition']),
        status: statusKey(j.str('status')),
        reason: j.str('reason'),
        buyerNote: j.str('buyerNote'),
        conversationId: j.intOrNull('conversationId'),
        createdAt: j.date('createdAt'),
        reviewedAt: j.date('reviewedAt'),
        buyer: ProductPerson(id: j.intOrNull('buyerId'), name: j.str('buyerName'), phone: j.str('buyerPhone')),
        seller: ProductPerson(id: j.intOrNull('sellerId'), name: j.str('sellerName'), phone: j.str('sellerPhone')),
      );

  /// رد التفاصيل شكله مختلف: الإعلان والطرفين جوه objects.
  factory PurchaseRequest.fromDetails(Map<String, dynamic> j) {
    final ad = j.obj('ad');
    final images = ad.strs('imageUrls');
    return PurchaseRequest(
      id: j.integer('id'),
      adId: ad.integer('id'),
      title: ad.str('title'),
      price: ad.dbl('price'),
      used: _usedOf(ad['condition']),
      imageUrl: images.isEmpty ? '' : images.first,
      status: statusKey(j.str('status')),
      reason: j.str('reason'),
      buyerNote: j.str('buyerNote'),
      conversationId: j.intOrNull('conversationId'),
      createdAt: j.date('createdAt'),
      reviewedAt: j.date('reviewedAt'),
      buyer: ProductPerson.fromJson(j.obj('buyer')),
      seller: ProductPerson.fromJson(j.obj('seller')),
    );
  }
}

class PurchaseDetails {
  final PurchaseRequest request;
  final List<DecisionEntry> history;
  const PurchaseDetails(this.request, this.history);

  factory PurchaseDetails.fromJson(Map<String, dynamic> j) =>
      PurchaseDetails(PurchaseRequest.fromDetails(j), j.objs('history').map(DecisionEntry.fromJson).toList());
}

/// طلب صاحب إعلان VIP يحذفه.
class VipDeletion {
  final int id;
  final int adId;
  final String title;
  final String imageUrl;
  final bool used;
  final String ownerName;
  final String ownerPhone;
  final String reason;
  final double? paid;
  final double? refund;
  final int? daysUsed;
  final DateTime? createdAt;

  const VipDeletion({
    required this.id,
    required this.adId,
    this.title = '',
    this.imageUrl = '',
    this.used = false,
    this.ownerName = '',
    this.ownerPhone = '',
    this.reason = '',
    this.paid,
    this.refund,
    this.daysUsed,
    this.createdAt,
  });

  factory VipDeletion.fromJson(Map<String, dynamic> j) => VipDeletion(
        id: j.integer('id'),
        adId: j.integer('adId'),
        title: j.str('title'),
        imageUrl: j.str('image'),
        used: isUsedCondition(j['condition']),
        ownerName: j.str('ownerName'),
        ownerPhone: j.str('ownerPhone'),
        reason: j.str('reason'),
        paid: j.dblOrNull('paid'),
        refund: j.dblOrNull('refund'),
        daysUsed: j.intOrNull('daysUsed'),
        createdAt: j.date('createdAt'),
      );
}

typedef OfferMessage = ({
  int id,
  bool fromSeller,
  String status,
  int days,
  double price,
  String note,
  int round,
  DateTime? createdAt,
  DateTime? expiresAt,
});

/// التفاوض على باقة: العروض بالترتيب وعدد العروض المضادة.
class OfferThread {
  final double price;
  final int days;
  final int countersUsed;
  final int countersLeft;
  final List<OfferMessage> offers;

  const OfferThread({
    this.price = 0,
    this.days = 0,
    this.countersUsed = 0,
    this.countersLeft = 3,
    this.offers = const [],
  });

  int get maxCounters => countersUsed + countersLeft;
  OfferMessage? get pending => offers.where((o) => o.status == 'Pending').lastOrNull;

  factory OfferThread.fromJson(Map<String, dynamic> j) => OfferThread(
        price: j.dbl('currentPrice'),
        days: j.integer('currentDays'),
        countersUsed: j.integer('countersUsed'),
        countersLeft: j.integer('countersLeft'),
        offers: [
          for (final o in j.objs('offers'))
            (
              id: o.integer('id'),
              fromSeller: o.str('side') == 'User',
              status: o.str('status'),
              days: o.integer('days'),
              price: o.dbl('price'),
              note: o.str('note'),
              round: o.integer('round'),
              createdAt: o.date('createdAt'),
              expiresAt: o.date('expiresAt'),
            ),
        ],
      );
}

class ProductsOverview {
  final SplitCount ads;
  final SplitCount promotions;
  final SplitCount complaints;
  final double? approvalRate;
  final double? averageMinutes;

  const ProductsOverview({
    this.ads = const SplitCount(),
    this.promotions = const SplitCount(),
    this.complaints = const SplitCount(),
    this.approvalRate,
    this.averageMinutes,
  });

  factory ProductsOverview.fromJson(Map<String, dynamic> j) => ProductsOverview(
        ads: SplitCount.fromJson(j.obj('adsReviewed')),
        promotions: SplitCount.fromJson(j.obj('promotionsDecided')),
        complaints: SplitCount.fromJson(j.obj('complaintsSolved')),
        approvalRate: j.dblOrNull('approvalRate'),
        averageMinutes: j.dblOrNull('averageReviewMinutes'),
      );
}

class ProductsReport {
  final DateTime? from;
  final DateTime? to;
  final SplitCount reviewed;
  final int approved;
  final int rejected;
  final int suspended;
  final int editRequested;
  final double? approvalRate;
  final double? averageMinutes;
  final double promotionRevenue;
  final List<({String name, SplitCount count})> categories;
  final Map<String, int> complaints;
  final Map<String, int> purchases;

  const ProductsReport({
    this.from,
    this.to,
    this.reviewed = const SplitCount(),
    this.approved = 0,
    this.rejected = 0,
    this.suspended = 0,
    this.editRequested = 0,
    this.approvalRate,
    this.averageMinutes,
    this.promotionRevenue = 0,
    this.categories = const [],
    this.complaints = const {},
    this.purchases = const {},
  });

  factory ProductsReport.fromJson(Map<String, dynamic> j) => ProductsReport(
        from: j.date('from'),
        to: j.date('to'),
        reviewed: SplitCount.fromJson(j.obj('reviewed')),
        approved: j.integer('approved'),
        rejected: j.integer('rejected'),
        suspended: j.integer('suspended'),
        editRequested: j.integer('editRequested'),
        approvalRate: j.dblOrNull('approvalRate'),
        averageMinutes: j.dblOrNull('averageReviewMinutes'),
        promotionRevenue: j.dbl('promotionRevenue'),
        categories: [
          for (final c in j.objs('byCategory')) (name: c.str('name'), count: SplitCount.fromJson(c)),
        ],
        complaints: _counts(j.obj('complaints')),
        purchases: _counts(j.obj('purchases')),
      );
}

typedef AuditItem = ({
  String group,
  String label,
  bool? used,
  String refKey,
  String title,
  String note,
  String by,
  DateTime? at,
});

class AuditPage implements PageData<AuditPage> {
  final List<AuditItem> items;
  @override
  final int total;
  final SplitCount conditions;
  const AuditPage({this.items = const [], this.total = 0, this.conditions = const SplitCount()});

  factory AuditPage.fromJson(Map<String, dynamic> j) => AuditPage(
        items: [
          for (final r in j.objs('items'))
            (
              group: r.str('group'),
              label: r.str('label'),
              used: r['condition'] == null ? null : isUsedCondition(r['condition']),
              refKey: r.str('refKey'),
              title: r.str('title'),
              note: r.str('note'),
              by: r.str('by'),
              at: r.date('at'),
            ),
        ],
        total: j.integer('total'),
        conditions: SplitCount.fromJson(j.obj('conditionCounts')),
      );

  @override
  int get loaded => items.length;

  @override
  AuditPage append(AuditPage next) =>
      AuditPage(items: [...items, ...next.items], total: next.total, conditions: next.conditions);
}

class ProductEscalation {
  final int id;
  final String refKey;
  final String title;
  final bool? used;
  final EscalationState state;

  const ProductEscalation({
    required this.id,
    required this.refKey,
    required this.title,
    this.used,
    this.state = const EscalationState(),
  });

  factory ProductEscalation.fromJson(Map<String, dynamic> j) => ProductEscalation(
        id: j.integer('id'),
        refKey: j.str('refKey'),
        title: j.str('title'),
        used: j['condition'] == null ? null : isUsedCondition(j['condition']),
        state: EscalationState.fromJson(j),
      );
}

/// إشعار من السيرفر.
class ProductsNotice {
  final String title;
  final String message;
  final String type;
  final int? refId;
  final DateTime? createdAt;

  const ProductsNotice({required this.title, this.message = '', this.type = '', this.refId, this.createdAt});

  factory ProductsNotice.fromJson(Map<String, dynamic> j) => ProductsNotice(
        title: j.str('title'),
        message: j.str('message'),
        type: j.str('type'),
        refId: j.intOrNull('refId'),
        createdAt: j.date('createdAt'),
      );

  /// النوع من غير القسم: «tm_redirected.used» ← «tm_redirected».
  String get baseType => type.split('.').first;

  /// ads / promotions / complaints / other.
  String get group => switch (baseType) {
        'ad_review' || 'tm_redirected' || 'tm_decision_overridden' || 'tm_decision_confirmed' => 'ads',
        'promotion_offer' || 'vip_ad_deletion' => 'promotions',
        'support_ticket' || 'used_complaint' || 'used_complaint_escalation' || 'auction_mismatch' => 'complaints',
        _ => 'other',
      };
}

typedef NoticePage = ({List<ProductsNotice> items, String? nextCursor});

typedef WalletMove = ({String title, double amount, String state, DateTime? at});

WalletMove walletMoveFrom(Map<String, dynamic> j) =>
    (title: j.str('title'), amount: j.dbl('amount'), state: j.str('state', 'done'), at: j.date('createdAt'));

List<T> mapList<T>(Object? data, T Function(Map<String, dynamic>) read) => asJsonList(data).map(read).toList();
