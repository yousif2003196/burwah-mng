import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// Couriers supervisor domain objects. Everything here comes from
/// `api/CouriersSupervisor/*`; nothing is filled in on the client.

/// Application status keys from the server.
abstract final class CourierStatus {
  static const pending = 'pending';
  static const onHold = 'onHold';
  static const approved = 'approved';
  static const rejected = 'rejected';
}

class ApplicationStats {
  final int pending;
  final int onHold;
  final int approvedToday;
  final int rejected;
  final int approved;
  final int expiringDocs;

  const ApplicationStats({
    required this.pending,
    required this.onHold,
    required this.approvedToday,
    required this.rejected,
    required this.approved,
    required this.expiringDocs,
  });
}

class CourierApplication {
  final int id;
  final String name;
  final String phone;
  final String? image;
  final int? age;
  final String vehicleType;
  final String plateNumber;
  final String governorate;
  final String city;
  final String status;
  final int docsPresent;
  final int docsTotal;
  final bool docsComplete;
  final List<String> missingDocs;
  final List<String> docsToReupload;
  final bool docReviewPending;
  final String reason;
  final DateTime? decidedAt;
  final DateTime? createdAt;
  final bool isSuspended;

  const CourierApplication({
    required this.id,
    required this.name,
    required this.phone,
    this.image,
    this.age,
    required this.vehicleType,
    required this.plateNumber,
    required this.governorate,
    required this.city,
    required this.status,
    required this.docsPresent,
    required this.docsTotal,
    required this.docsComplete,
    required this.missingDocs,
    required this.docsToReupload,
    required this.docReviewPending,
    required this.reason,
    this.decidedAt,
    this.createdAt,
    required this.isSuspended,
  });

  String get code => 'MN-$id';
}

class ApplicationsPage {
  final int total;
  final bool hasMore;
  final List<CourierApplication> items;
  const ApplicationsPage({required this.total, required this.hasMore, required this.items});
}

/// One uploaded document. state: ok / missing / expired / expiring / reupload.
class CourierDocument {
  final String key;
  final String label;
  final String labelEn;
  final String? url;
  final String state;
  final DateTime? expiresAt;

  /// `expiry` (the date printed on the ID / licences), `issued` (the criminal
  /// record's issue date; it is valid 6 months), or null (no date).
  final String? dateKind;
  final DateTime? issuedAt;

  const CourierDocument({
    required this.key,
    required this.label,
    required this.labelEn,
    this.url,
    required this.state,
    this.expiresAt,
    this.dateKind,
    this.issuedAt,
  });

  bool get hasDate => dateKind != null;

  /// The date the supervisor checks against the picture.
  DateTime? get shownDate => dateKind == 'issued' ? issuedAt : expiresAt;

  bool get isPdf => (url ?? '').toLowerCase().endsWith('.pdf');
}

class ApplicationDetails {
  final CourierApplication summary;
  final String email;
  final DateTime? birthDate;
  final String address;
  final String requestedArea;
  final String previousExperience;
  final List<CourierDocument> documents;

  const ApplicationDetails({
    required this.summary,
    required this.email,
    this.birthDate,
    required this.address,
    required this.requestedArea,
    required this.previousExperience,
    required this.documents,
  });
}

class ExpiringDocument {
  final int courierId;
  final String name;
  final String phone;
  final String docKey;
  final String docLabel;
  final String docLabelEn;
  final DateTime? expiresAt;
  final int daysLeft;
  final bool expired;
  final DateTime? alertSentAt;
  final bool suspendedForDoc;

  /// Uploaded with no date (old couriers mostly): the supervisor sets it from the picture.
  final bool missingDate;
  final String? dateKind;
  final String? docUrl;

  const ExpiringDocument({
    this.missingDate = false,
    this.dateKind,
    this.docUrl,
    required this.courierId,
    required this.name,
    required this.phone,
    required this.docKey,
    required this.docLabel,
    required this.docLabelEn,
    this.expiresAt,
    required this.daysLeft,
    required this.expired,
    this.alertSentAt,
    required this.suspendedForDoc,
  });
}

typedef GeoPoint = ({double lat, double lng});

/// state: free / busy / cash / offline / suspended.
class LiveCourier {
  final int id;
  final String name;
  final String phone;
  final String? image;
  final String vehicleType;
  final GeoPoint? position;
  final DateTime? lastSeenAt;
  final bool online;
  final String state;
  final int? activeOrderId;
  final double cashInHand;
  final double cashLimit;
  final String city;
  final int? cityId;

  /// The active trip (busy couriers only).
  final CourierRoute? route;

  const LiveCourier({
    required this.id,
    required this.name,
    required this.phone,
    this.image,
    required this.vehicleType,
    this.position,
    this.lastSeenAt,
    required this.online,
    required this.state,
    this.activeOrderId,
    required this.cashInHand,
    required this.cashLimit,
    required this.city,
    this.cityId,
    this.route,
  });
}

/// A busy courier's trip: stage is `to_pickup` (heading to the store) or
/// `to_customer` (picked up, heading to the customer).
class CourierRoute {
  final int orderId;
  final String stage;
  final GeoPoint? pickup;
  final String pickupName;
  final GeoPoint? dropoff;
  final String dropoffAddress;

  const CourierRoute({
    required this.orderId,
    required this.stage,
    this.pickup,
    this.pickupName = '',
    this.dropoff,
    this.dropoffAddress = '',
  });

  bool get toPickup => stage == 'to_pickup';
}

/// An order on the live map. category: `open` (no courier yet),
/// `cod_pending` (cash order awaiting the supervisor), `assigned` (courier
/// heading to the store) or `in_progress` (picked up / on the way).
class LiveOrder {
  final int id;
  final String category;
  final GeoPoint? pickup;
  final String pickupName;
  final GeoPoint? dropoff;
  final String dropoffAddress;
  final String city;
  final DateTime? createdAt;
  final int waitingMinutes;
  final bool isCash;

  /// No online courier within 5 km of the pickup.
  final bool uncovered;

  /// Two hours without a courier (gone from the couriers' radar).
  final bool stale;
  final int? courierId;
  final String courierName;

  const LiveOrder({
    required this.id,
    required this.category,
    this.pickup,
    this.pickupName = '',
    this.dropoff,
    this.dropoffAddress = '',
    this.city = '',
    this.createdAt,
    required this.waitingMinutes,
    this.isCash = false,
    this.uncovered = false,
    this.stale = false,
    this.courierId,
    this.courierName = '',
  });

  bool get unassigned => category == 'open';
}

class UncoveredArea {
  final int orderId;
  final GeoPoint center;
  final double radiusKm;
  final int waitingMinutes;
  final String city;
  final String pickupName;

  /// عدّى ساعتين من غير مندوب (اختفى من رادار المناديب).
  final bool stale;
  const UncoveredArea({
    required this.orderId,
    required this.center,
    required this.radiusKm,
    required this.waitingMinutes,
    this.city = '',
    this.pickupName = '',
    this.stale = false,
  });
}

class LiveSnapshot {
  final int free;
  final int busy;
  final int withCash;
  final int offline;
  final int uncoveredAreas;
  final List<LiveCourier> couriers;
  final List<UncoveredArea> uncovered;
  final List<LiveOrder> orders;

  /// The server capped [orders] (500).
  final bool ordersTruncated;
  final int openOrders;
  final int codPending;
  final int assignedOrders;
  final int inProgressOrders;
  final int staleOrders;
  final List<ScopeCity> cities;
  final DateTime? updatedAt;

  const LiveSnapshot({
    required this.free,
    required this.busy,
    required this.withCash,
    required this.offline,
    required this.uncoveredAreas,
    required this.couriers,
    required this.uncovered,
    this.orders = const [],
    this.ordersTruncated = false,
    this.openOrders = 0,
    this.codPending = 0,
    this.assignedOrders = 0,
    this.inProgressOrders = 0,
    this.staleOrders = 0,
    required this.cities,
    this.updatedAt,
  });
}

/// Courier work zone: a polygon (points) or a circle (center + radius).
class CourierZone {
  final String type;
  final List<GeoPoint> points;
  final GeoPoint? center;
  final double? radiusKm;
  final List<String> areas;
  final double? areaKm2;

  const CourierZone({
    required this.type,
    this.points = const [],
    this.center,
    this.radiusKm,
    this.areas = const [],
    this.areaKm2,
  });

  bool get isCircle => type == 'circle';

  Map<String, Object?> toJson() => {
        'type': type,
        'points': isCircle ? null : points.map((p) => [p.lat, p.lng]).toList(),
        'center': center == null || !isCircle ? null : [center!.lat, center!.lng],
        'radiusKm': isCircle ? radiusKm : null,
        'areas': areas,
      };
}

class CourierSuspension {
  final DateTime? until;
  final String reason;
  final String message;
  final bool afterTrip;
  final String? forDoc;
  const CourierSuspension({this.until, required this.reason, required this.message, required this.afterTrip, this.forDoc});
}

/// stage: to_merchant / picked_up / on_the_way / delivered.
class CurrentTrip {
  final int id;
  final String stage;
  final String customerName;
  final String customerPhone;
  final List<({String name, bool pickedUp})> merchants;
  final GeoPoint? pickup;
  final GeoPoint? dropoff;
  final String dropoffAddress;
  final DateTime? acceptedAt;
  final double total;
  final double cash;

  const CurrentTrip({
    required this.id,
    required this.stage,
    required this.customerName,
    required this.customerPhone,
    required this.merchants,
    this.pickup,
    this.dropoff,
    required this.dropoffAddress,
    this.acceptedAt,
    required this.total,
    required this.cash,
  });
}

class CourierCash {
  final double total;
  final double merchants;
  final double app;
  final List<({String name, double amount})> byMerchant;
  final double limit;
  final int alertPercent;
  final bool stopAtLimit;
  final double percent;

  const CourierCash({
    required this.total,
    required this.merchants,
    required this.app,
    required this.byMerchant,
    required this.limit,
    required this.alertPercent,
    required this.stopAtLimit,
    required this.percent,
  });
}

class CourierProfile {
  final int id;
  final String name;
  final String phone;
  final String? image;
  final String vehicleType;
  final String plateNumber;
  final double? rating;
  final String city;
  final GeoPoint? position;
  final DateTime? lastSeenAt;
  final bool online;
  final int tripsToday;
  final CourierSuspension? suspension;
  final CourierZone? zone;
  final CurrentTrip? currentOrder;
  final CourierCash cash;

  const CourierProfile({
    required this.id,
    required this.name,
    required this.phone,
    this.image,
    required this.vehicleType,
    required this.plateNumber,
    this.rating,
    required this.city,
    this.position,
    this.lastSeenAt,
    required this.online,
    required this.tripsToday,
    this.suspension,
    this.zone,
    this.currentOrder,
    required this.cash,
  });
}

class CourierTrip {
  final int id;
  final String status;
  final double total;
  final bool cash;
  final DateTime? createdAt;
  final DateTime? deliveredAt;
  final String dropoffAddress;
  const CourierTrip({
    required this.id,
    required this.status,
    required this.total,
    required this.cash,
    this.createdAt,
    this.deliveredAt,
    required this.dropoffAddress,
  });
}

class PendingAssignment {
  final int id;
  final int courierId;
  final String courierName;
  final DateTime? assignedAt;
  final DateTime? expiresAt;
  final bool outOfZone;
  const PendingAssignment({
    required this.id,
    required this.courierId,
    required this.courierName,
    this.assignedAt,
    this.expiresAt,
    required this.outOfZone,
  });
}

class AssignOrder {
  final int id;
  final String pickupName;
  final String pickupAddress;
  final String dropoffAddress;
  final double? distanceKm;
  final double cash;
  final double total;
  final int waitingMinutes;
  final bool late;
  final String city;
  final PendingAssignment? assignment;

  const AssignOrder({
    required this.id,
    required this.pickupName,
    required this.pickupAddress,
    required this.dropoffAddress,
    this.distanceKm,
    required this.cash,
    required this.total,
    required this.waitingMinutes,
    required this.late,
    required this.city,
    this.assignment,
  });
}

class AssignCandidate {
  final int id;
  final String name;
  final String? image;
  final String vehicleType;
  final String state;
  final bool online;
  final double cashInHand;
  final double cashLimit;
  final bool atCashLimit;
  final double? distanceKm;
  final bool inZone;

  /// أول مندوب في ترتيب السيرفر (الأقرب لنقطة الاستلام).
  final bool nearest;

  const AssignCandidate({
    required this.id,
    required this.name,
    this.image,
    required this.vehicleType,
    required this.state,
    required this.online,
    required this.cashInHand,
    required this.cashLimit,
    required this.atCashLimit,
    this.distanceKm,
    required this.inZone,
    this.nearest = false,
  });
}

/// priority: normal / high / urgent. state: new / following / escalated / resolved.
class CourierTicket {
  final int id;
  final String code;
  final String title;
  final String description;
  final String priority;
  final String state;
  final int? orderId;
  final int? courierId;
  final String courierName;
  final String courierPhone;
  final String resolution;
  final DateTime? createdAt;

  const CourierTicket({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.priority,
    required this.state,
    this.orderId,
    this.courierId,
    required this.courierName,
    required this.courierPhone,
    required this.resolution,
    this.createdAt,
  });
}

class TicketsPage {
  final Map<String, int> counts;
  final List<CourierTicket> items;
  const TicketsPage({required this.counts, required this.items});
}

class CouriersSupervisorProfile {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String? image;
  final String governorate;
  final List<ScopeCity> cities;
  final bool allCities;

  /// مشرف المناديب العام: ملوش محافظة، وبيمسك المناطق اللي مفيهاش مشرف مناديب.
  final bool isGeneral;
  final String managerName;
  final double custodyOnHand;
  final double pendingDeposits;

  /// Custody hand-over requests couriers sent that wait for this supervisor.
  final int handoverRequests;

  const CouriersSupervisorProfile({
    this.handoverRequests = 0,
    this.isGeneral = false,
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.image,
    required this.governorate,
    required this.cities,
    required this.allCities,
    required this.managerName,
    required this.custodyOnHand,
    required this.pendingDeposits,
  });
}

/// status: pending / confirmed / rejected.
class CustodyDepositEntry {
  final int id;
  final double amount;
  final DateTime? depositDate;
  final String referenceNumber;
  final String? receiptUrl;
  final String receiptKind;
  final String status;
  final String rejectReason;
  final DateTime? createdAt;

  const CustodyDepositEntry({
    required this.id,
    required this.amount,
    this.depositDate,
    required this.referenceNumber,
    this.receiptUrl,
    required this.receiptKind,
    required this.status,
    required this.rejectReason,
    this.createdAt,
  });
}

/// A courier asked to hand his custody (cash collected on orders) to the
/// supervisor. status: pending / confirmed / rejected / cancelled.
/// [cashInHand], [merchantsAmount] and [appAmount] are the courier's custody
/// right now, sent only while the request is pending.
class CourierHandoverRequest {
  final int id;
  final int courierId;
  final String courierName;
  final String courierPhone;
  final String? courierImage;
  final double amount;
  final String note;
  final String status;
  final String rejectReason;
  final DateTime? createdAt;
  final double? cashInHand;
  final double? merchantsAmount;
  final double? appAmount;

  const CourierHandoverRequest({
    required this.id,
    required this.courierId,
    required this.courierName,
    required this.courierPhone,
    this.courierImage,
    required this.amount,
    required this.note,
    required this.status,
    required this.rejectReason,
    this.createdAt,
    this.cashInHand,
    this.merchantsAmount,
    this.appAmount,
  });

  bool get isPending => status == 'pending';
}

class HandoverRequestsPage {
  final int pendingCount;
  final double pendingAmount;
  final List<CourierHandoverRequest> items;
  const HandoverRequestsPage({required this.pendingCount, required this.pendingAmount, required this.items});
}

class CashHandoverEntry {
  final int courierId;
  final String courierName;
  final double amount;
  final DateTime? createdAt;
  const CashHandoverEntry({required this.courierId, required this.courierName, required this.amount, this.createdAt});
}

class CompanyAccount {
  final String bankName;
  final String accountName;
  final String accountNumber;
  const CompanyAccount({required this.bankName, required this.accountName, required this.accountNumber});
}

class CustodyOverview {
  final double onHand;
  final double pendingDeposits;
  final double confirmedDeposits;
  final CompanyAccount? companyAccount;
  final List<CashHandoverEntry> handovers;
  final List<CustodyDepositEntry> deposits;

  const CustodyOverview({
    required this.onHand,
    required this.pendingDeposits,
    required this.confirmedDeposits,
    this.companyAccount,
    required this.handovers,
    required this.deposits,
  });

  /// Couriers whose cash is still with the supervisor (not deposited yet).
  int get couriersCount => handovers.map((h) => h.courierId).toSet().length;
}

class CourierLimit {
  final int courierId;
  final String name;
  final String? image;
  final double? limit;
  final double cashInHand;
  const CourierLimit({required this.courierId, required this.name, this.image, this.limit, required this.cashInHand});
}

class CashLimits {
  final double generalLimit;
  final int alertPercent;
  final bool stopCashAtLimit;
  final List<CourierLimit> overrides;
  final List<CourierLimit> couriers;

  const CashLimits({
    required this.generalLimit,
    required this.alertPercent,
    required this.stopCashAtLimit,
    required this.overrides,
    required this.couriers,
  });
}

/// type: join / trips / zones / assign / support / cash / other.
class DecisionEntry {
  final int id;
  final String type;
  final String action;
  final String subject;
  final String details;
  final int? refId;
  final int? reviewSeconds;
  final DateTime? createdAt;

  const DecisionEntry({
    required this.id,
    required this.type,
    required this.action,
    required this.subject,
    required this.details,
    this.refId,
    this.reviewSeconds,
    this.createdAt,
  });
}

class DecisionsPage {
  final int total;
  final bool hasMore;
  final List<DecisionEntry> items;
  const DecisionsPage({required this.total, required this.hasMore, required this.items});
}
