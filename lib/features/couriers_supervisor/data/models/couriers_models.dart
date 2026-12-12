import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';

/// JSON → entities for `api/CouriersSupervisor/*` (camelCase keys).
abstract final class CouriersModels {
  static GeoPoint? point(Map<String, dynamic> j, String lat, String lng) {
    final a = j.dblOrNull(lat);
    final b = j.dblOrNull(lng);
    if (a == null || b == null || (a == 0 && b == 0)) return null;
    return (lat: a, lng: b);
  }

  static GeoPoint? pair(Object? value) {
    if (value is List && value.length == 2) {
      final a = value[0], b = value[1];
      if (a is num && b is num) return (lat: a.toDouble(), lng: b.toDouble());
    }
    return null;
  }

  static ApplicationStats stats(Map<String, dynamic> j) => ApplicationStats(
        pending: j.integer('pending'),
        onHold: j.integer('onHold'),
        approvedToday: j.integer('approvedToday'),
        rejected: j.integer('rejected'),
        approved: j.integer('approved'),
        expiringDocs: j.integer('expiringDocs'),
      );

  static CourierApplication application(Map<String, dynamic> j) => CourierApplication(
        id: j.integer('id'),
        name: j.str('name'),
        phone: j.str('phone'),
        image: j.strOrNull('image'),
        age: j.intOrNull('age'),
        vehicleType: j.str('vehicleType'),
        plateNumber: j.str('plateNumber'),
        governorate: j.str('governorate'),
        city: j.str('city'),
        status: j.str('status', CourierStatus.pending),
        docsPresent: j.integer('docsPresent'),
        docsTotal: j.integer('docsTotal', 6),
        docsComplete: j.flag('docsComplete'),
        missingDocs: j.strs('missingDocs'),
        docsToReupload: j.strs('docsToReupload'),
        docReviewPending: j.flag('docReviewPending'),
        reason: j.str('reason'),
        decidedAt: j.date('decidedAt'),
        createdAt: j.date('createdAt'),
        isSuspended: j.flag('isSuspended'),
      );

  static ApplicationsPage applications(Map<String, dynamic> j) => ApplicationsPage(
        total: j.integer('total'),
        hasMore: j.flag('hasMore'),
        items: j.objs('items').map(application).toList(),
      );

  static CourierDocument document(Map<String, dynamic> j) => CourierDocument(
        key: j.str('key'),
        label: j.str('label'),
        labelEn: j.str('labelEn', j.str('label')),
        url: j.strOrNull('url'),
        state: j.str('state', 'missing'),
        expiresAt: j.date('expiresAt'),
        dateKind: j.strOrNull('dateKind'),
        issuedAt: j.date('issuedAt'),
      );

  static ApplicationDetails details(Map<String, dynamic> j) => ApplicationDetails(
        summary: application(j.obj('summary')),
        email: j.str('email'),
        birthDate: j.date('birthDate'),
        address: j.str('address'),
        requestedArea: j.str('requestedArea'),
        previousExperience: j.str('previousExperience'),
        documents: j.objs('documents').map(document).toList(),
      );

  static ExpiringDocument expiring(Map<String, dynamic> j) => ExpiringDocument(
        courierId: j.integer('courierId'),
        name: j.str('name'),
        phone: j.str('phone'),
        docKey: j.str('docKey'),
        docLabel: j.str('docLabel'),
        docLabelEn: j.str('docLabelEn', j.str('docLabel')),
        expiresAt: j.date('expiresAt'),
        daysLeft: j.integer('daysLeft'),
        expired: j.flag('expired'),
        alertSentAt: j.date('alertSentAt'),
        suspendedForDoc: j.flag('suspendedForDoc'),
        missingDate: j.flag('missingDate'),
        dateKind: j.strOrNull('dateKind'),
        docUrl: j.strOrNull('docUrl'),
      );

  static ScopeCity city(Map<String, dynamic> j) =>
      ScopeCity(j.integer('id'), j.str('name'), j.str('nameEn', j.str('name')));

  static LiveCourier liveCourier(Map<String, dynamic> j) => LiveCourier(
        id: j.integer('id'),
        name: j.str('name'),
        phone: j.str('phone'),
        image: j.strOrNull('image'),
        vehicleType: j.str('vehicleType'),
        position: point(j, 'lat', 'lng'),
        lastSeenAt: j.date('lastSeenAt'),
        online: j.flag('online'),
        state: j.str('state', 'offline'),
        activeOrderId: j.intOrNull('activeOrderId'),
        cashInHand: j.dbl('cashInHand'),
        cashLimit: j.dbl('cashLimit'),
        city: j.str('city'),
        cityId: j.intOrNull('cityId'),
        route: courierRoute(j.objOrNull('route')),
      );

  static CourierRoute? courierRoute(Map<String, dynamic>? j) {
    if (j == null || j.isEmpty) return null;
    return CourierRoute(
      orderId: j.integer('orderId'),
      stage: j.str('stage', 'to_pickup'),
      pickup: point(j, 'pickupLat', 'pickupLng'),
      pickupName: j.str('pickupName'),
      dropoff: point(j, 'dropoffLat', 'dropoffLng'),
      dropoffAddress: j.str('dropoffAddress'),
    );
  }

  static LiveOrder liveOrder(Map<String, dynamic> j) => LiveOrder(
        id: j.integer('id'),
        category: j.str('category', 'open'),
        pickup: point(j, 'pickupLat', 'pickupLng'),
        pickupName: j.str('pickupName'),
        dropoff: point(j, 'dropoffLat', 'dropoffLng'),
        dropoffAddress: j.str('dropoffAddress'),
        city: j.str('city'),
        createdAt: j.date('createdAt'),
        waitingMinutes: j.integer('waitingMinutes'),
        isCash: j.flag('isCash'),
        uncovered: j.flag('uncovered'),
        stale: j.flag('stale'),
        courierId: j.intOrNull('courierId'),
        courierName: j.str('courierName'),
      );

  static LiveSnapshot live(Map<String, dynamic> j) {
    final stats = j.obj('stats');
    return LiveSnapshot(
      free: stats.integer('free'),
      busy: stats.integer('busy'),
      withCash: stats.integer('withCash'),
      offline: stats.integer('offline'),
      uncoveredAreas: stats.integer('uncoveredAreas'),
      couriers: j.objs('couriers').map(liveCourier).toList(),
      uncovered: j
          .objs('uncovered')
          .map((u) => (u, point(u, 'lat', 'lng')))
          .where((e) => e.$2 != null)
          .map((e) => UncoveredArea(
                orderId: e.$1.integer('orderId'),
                center: e.$2!,
                radiusKm: e.$1.dbl('radiusKm', 2),
                waitingMinutes: e.$1.integer('waitingMinutes'),
                city: e.$1.str('city'),
                pickupName: e.$1.str('pickupName'),
                stale: e.$1.flag('stale'),
              ))
          .toList(),
      orders: j.objs('orders').map(liveOrder).toList(),
      ordersTruncated: j.flag('ordersTruncated'),
      openOrders: stats.integer('openOrders'),
      codPending: stats.integer('codPending'),
      assignedOrders: stats.integer('assignedOrders'),
      inProgressOrders: stats.integer('inProgressOrders'),
      staleOrders: stats.integer('staleOrders'),
      cities: j.objs('cities').map(city).toList(),
      updatedAt: j.date('updatedAt'),
    );
  }

  static CourierZone? zone(Map<String, dynamic>? j) {
    if (j == null || j.isEmpty) return null;
    final raw = j['points'];
    return CourierZone(
      type: j.str('type', 'polygon'),
      points: raw is List ? raw.map(pair).whereType<GeoPoint>().toList() : const [],
      center: pair(j['center']),
      radiusKm: j.dblOrNull('radiusKm'),
      areas: j.strs('areas'),
      areaKm2: j.dblOrNull('areaKm2'),
    );
  }

  static CourierProfile courier(Map<String, dynamic> j) {
    final s = j.objOrNull('suspension');
    final o = j.objOrNull('currentOrder');
    final c = j.obj('cash');
    return CourierProfile(
      id: j.integer('id'),
      name: j.str('name'),
      phone: j.str('phone'),
      image: j.strOrNull('image'),
      vehicleType: j.str('vehicleType'),
      plateNumber: j.str('plateNumber'),
      rating: j.dblOrNull('rating'),
      city: j.str('city'),
      position: point(j, 'lat', 'lng'),
      lastSeenAt: j.date('lastSeenAt'),
      online: j.flag('online'),
      tripsToday: j.integer('tripsToday'),
      suspension: s == null
          ? null
          : CourierSuspension(
              until: s.date('until'),
              reason: s.str('reason'),
              message: s.str('message'),
              afterTrip: s.flag('afterTrip'),
              forDoc: s.strOrNull('forDoc'),
            ),
      zone: zone(j.objOrNull('zone')),
      currentOrder: o == null
          ? null
          : CurrentTrip(
              id: o.integer('id'),
              stage: o.str('stage'),
              customerName: o.str('customerName'),
              customerPhone: o.str('customerPhone'),
              merchants: o.objs('merchants').map((m) => (name: m.str('name'), pickedUp: m.flag('pickedUp'))).toList(),
              pickup: point(o, 'pickupLat', 'pickupLng'),
              dropoff: point(o, 'dropoffLat', 'dropoffLng'),
              dropoffAddress: o.str('dropoffAddress'),
              acceptedAt: o.date('acceptedAt'),
              total: o.dbl('total'),
              cash: o.dbl('cash'),
            ),
      cash: CourierCash(
        total: c.dbl('total'),
        merchants: c.dbl('merchants'),
        app: c.dbl('app'),
        byMerchant: c.objs('byMerchant').map((m) => (name: m.str('name'), amount: m.dbl('amount'))).toList(),
        limit: c.dbl('limit'),
        alertPercent: c.integer('alertPercent', 80),
        stopAtLimit: c.flag('stopAtLimit'),
        percent: c.dbl('percent'),
      ),
    );
  }

  static CourierTrip trip(Map<String, dynamic> j) => CourierTrip(
        id: j.integer('id'),
        status: j.str('status'),
        total: j.dbl('total'),
        cash: j.flag('cash'),
        createdAt: j.date('createdAt'),
        deliveredAt: j.date('deliveredAt'),
        dropoffAddress: j.str('dropoffAddress'),
      );

  static AssignOrder assignOrder(Map<String, dynamic> j) {
    final a = j.objOrNull('assignment');
    return AssignOrder(
      id: j.integer('id'),
      pickupName: j.str('pickupName'),
      pickupAddress: j.str('pickupAddress'),
      dropoffAddress: j.str('dropoffAddress'),
      distanceKm: j.dblOrNull('distanceKm'),
      cash: j.dbl('cash'),
      total: j.dbl('total'),
      waitingMinutes: j.integer('waitingMinutes'),
      late: j.flag('late'),
      city: j.str('city'),
      assignment: a == null
          ? null
          : PendingAssignment(
              id: a.integer('id'),
              courierId: a.integer('courierId'),
              courierName: a.str('courierName'),
              assignedAt: a.date('assignedAt'),
              expiresAt: a.date('expiresAt'),
              outOfZone: a.flag('outOfZone'),
            ),
    );
  }

  static AssignCandidate candidate(Map<String, dynamic> j) => AssignCandidate(
        id: j.integer('id'),
        name: j.str('name'),
        image: j.strOrNull('image'),
        vehicleType: j.str('vehicleType'),
        state: j.str('state', 'offline'),
        online: j.flag('isOnline', j.flag('online')),
        cashInHand: j.dbl('cashInHand'),
        cashLimit: j.dbl('cashLimit'),
        atCashLimit: j.flag('atCashLimit'),
        distanceKm: j.dblOrNull('distanceKm'),
        inZone: j.flag('inZone', true),
        nearest: j.flag('nearest'),
      );

  static TicketsPage tickets(Map<String, dynamic> j) {
    final counts = j.obj('counts');
    return TicketsPage(
      counts: {for (final k in counts.keys) k: counts.integer(k)},
      items: j
          .objs('items')
          .map((t) => CourierTicket(
                id: t.integer('id'),
                code: t.str('code'),
                title: t.str('title'),
                description: t.str('description'),
                priority: t.str('priority', 'normal'),
                state: t.str('state', 'new'),
                orderId: t.intOrNull('orderId'),
                courierId: t.intOrNull('courierId'),
                courierName: t.str('courierName'),
                courierPhone: t.str('courierPhone'),
                resolution: t.str('resolution'),
                createdAt: t.date('createdAt'),
              ))
          .toList(),
    );
  }

  static CouriersSupervisorProfile profile(Map<String, dynamic> j) {
    final custody = j.obj('custody');
    return CouriersSupervisorProfile(
      id: j.integer('id'),
      name: j.str('name'),
      email: j.str('email'),
      phone: j.str('phone'),
      image: j.strOrNull('image'),
      governorate: j.str('governorate'),
      cities: j.objs('cities').map(city).toList(),
      allCities: j.flag('allCities', true),
      isGeneral: j.flag('isGeneral'),
      managerName: j.objOrNull('manager')?.str('name') ?? '',
      custodyOnHand: custody.dbl('onHand'),
      pendingDeposits: custody.dbl('pendingDeposits'),
      handoverRequests: custody.integer('handoverRequests'),
    );
  }

  static CourierHandoverRequest handoverRequest(Map<String, dynamic> j) => CourierHandoverRequest(
        id: j.integer('id'),
        courierId: j.integer('courierId'),
        courierName: j.str('courierName'),
        courierPhone: j.str('courierPhone'),
        courierImage: j.strOrNull('courierImage'),
        amount: j.dbl('amount'),
        note: j.str('note'),
        status: j.str('status', 'pending'),
        rejectReason: j.str('rejectReason'),
        createdAt: j.date('createdAt'),
        cashInHand: j.dblOrNull('cashInHand'),
        merchantsAmount: j.dblOrNull('merchantsAmount'),
        appAmount: j.dblOrNull('appAmount'),
      );

  static HandoverRequestsPage handoverRequests(Map<String, dynamic> j) {
    final counts = j.obj('counts');
    return HandoverRequestsPage(
      pendingCount: counts.integer('pending'),
      pendingAmount: counts.dbl('pendingAmount'),
      items: j.objs('items').map(handoverRequest).toList(),
    );
  }

  static CustodyDepositEntry deposit(Map<String, dynamic> j) => CustodyDepositEntry(
        id: j.integer('id'),
        amount: j.dbl('amount'),
        depositDate: j.date('depositDate'),
        referenceNumber: j.str('referenceNumber'),
        receiptUrl: j.strOrNull('receiptUrl'),
        receiptKind: j.str('receiptKind', 'image'),
        status: j.str('status', 'pending'),
        rejectReason: j.str('rejectReason'),
        createdAt: j.date('createdAt'),
      );

  static CustodyOverview custody(Map<String, dynamic> j) {
    final account = j.objOrNull('companyAccount');
    return CustodyOverview(
      onHand: j.dbl('onHand'),
      pendingDeposits: j.dbl('pendingDeposits'),
      confirmedDeposits: j.dbl('confirmedDeposits'),
      companyAccount: account == null
          ? null
          : CompanyAccount(
              bankName: account.str('bankName'),
              accountName: account.str('accountName'),
              accountNumber: account.str('accountNumber'),
            ),
      handovers: j
          .objs('handovers')
          .map((h) => CashHandoverEntry(
                courierId: h.integer('courierId'),
                courierName: h.str('courierName'),
                amount: h.dbl('amount'),
                createdAt: h.date('createdAt'),
              ))
          .toList(),
      deposits: j.objs('deposits').map(deposit).toList(),
    );
  }

  static CourierLimit _limit(Map<String, dynamic> j) => CourierLimit(
        courierId: j.integer('courierId', j.integer('id')),
        name: j.str('name'),
        image: j.strOrNull('image'),
        limit: j.dblOrNull('limit'),
        cashInHand: j.dbl('cashInHand'),
      );

  static CashLimits cashLimits(Map<String, dynamic> j) => CashLimits(
        generalLimit: j.dbl('generalLimit'),
        alertPercent: j.integer('alertPercent', 80),
        stopCashAtLimit: j.flag('stopCashAtLimit', true),
        overrides: j.objs('overrides').map(_limit).toList(),
        couriers: j.objs('couriers').map(_limit).toList(),
      );

  static DecisionsPage decisions(Map<String, dynamic> j) => DecisionsPage(
        total: j.integer('total'),
        hasMore: j.flag('hasMore'),
        items: j
            .objs('items')
            .map((d) => DecisionEntry(
                  id: d.integer('id'),
                  type: d.str('type', 'other'),
                  action: d.str('action'),
                  subject: d.str('subject'),
                  details: d.str('details'),
                  refId: d.intOrNull('refId'),
                  reviewSeconds: d.intOrNull('reviewSeconds'),
                  createdAt: d.date('createdAt'),
                ))
            .toList(),
      );
}
