import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_misc.dart';

/// مشرف وصلني: طلبات وصلني ومشوار المطار (عرض + إلغاء بس) وطلبات مقدمي
/// خدمة وصلني (قبول / تعليق / رفض / محادثة).
ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

String? _s(Object? v) {
  final t = '${v ?? ''}'.trim();
  return t.isEmpty || t == 'null' ? null : t;
}

int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);
int? _ni(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double? _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
bool _b(Object? v) => v == true || '$v' == 'true';

/// طلب وصلني / مشوار مطار كما يرجع من السيرفر.
class WasalnyRide {
  final int id;
  final String code;
  final String? service;
  final bool isAirport;
  final String? option;
  final String? vehicle;
  final int customerId;
  final String? customerName;
  final String? customerPhone;
  final String? customerEmail;
  final String? customerImage;
  final String? governorate;
  final String? city;
  final String? pickupAddress;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final String? deliveryAddress;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final double? distanceKm;
  final double? price;
  final DateTime? preferredDate;
  final String? preferredTime;
  final String? description;
  final String? attachmentUrl;
  final String? airportName;
  final bool? isToAirport;
  final String? flightTime;
  final int? passengers;
  final int? luggage;
  final int? largeLuggage;
  final int? smallLuggage;
  final bool isShared;

  /// مشوار المطار: new | awaiting_publish | published | full | expired | cancelled.
  final String? stage;
  final String? stageAr;

  /// المشتركة: الحسابات اللي فيها (صاحبها + اللي انضم)، من أقصى [maxAccounts].
  final int accounts;
  final int maxAccounts;
  final bool canPublish;
  final bool canRemovePeople;

  /// مشتركة ومحدش انضملها: المشرف يقدر يحولها فردية.
  final bool canMakePrivate;

  /// مشتركة ومحدش انضملها والإقلاع خلال 24 ساعة.
  final bool needsPartnerSoon;

  /// صاحب الرحلة واللي انضموا ببياناتهم كاملة (في التفاصيل بس).
  final List<WasalnyRidePerson> people;

  /// pending | auto_rejected | cancelled | cancelled_by_customer | ...
  final String status;
  final String? statusAr;
  final String? reason;
  final String? closedBy;
  final DateTime? closedAt;
  final DateTime? createdAt;
  final DateTime? autoRejectAt;

  const WasalnyRide({
    required this.id,
    required this.code,
    this.service,
    this.isAirport = false,
    this.option,
    this.vehicle,
    required this.customerId,
    this.customerName,
    this.customerPhone,
    this.customerEmail,
    this.customerImage,
    this.governorate,
    this.city,
    this.pickupAddress,
    this.pickupLatitude,
    this.pickupLongitude,
    this.deliveryAddress,
    this.deliveryLatitude,
    this.deliveryLongitude,
    this.distanceKm,
    this.price,
    this.preferredDate,
    this.preferredTime,
    this.description,
    this.attachmentUrl,
    this.airportName,
    this.isToAirport,
    this.flightTime,
    this.passengers,
    this.luggage,
    this.largeLuggage,
    this.smallLuggage,
    this.isShared = false,
    this.stage,
    this.stageAr,
    this.accounts = 1,
    this.maxAccounts = 1,
    this.canPublish = false,
    this.canRemovePeople = false,
    this.canMakePrivate = false,
    this.needsPartnerSoon = false,
    this.people = const [],
    required this.status,
    this.statusAr,
    this.reason,
    this.closedBy,
    this.closedAt,
    this.createdAt,
    this.autoRejectAt,
  });

  factory WasalnyRide.fromJson(Map json) => WasalnyRide(
        id: _i(json['id']),
        code: _s(json['code']) ?? 'SRV-${json['id']}',
        service: _s(json['service']),
        isAirport: _b(json['isAirport']),
        option: _s(json['option']),
        vehicle: _s(json['vehicle']),
        customerId: _i(json['customerId']),
        customerName: _s(json['customerName']),
        customerPhone: _s(json['customerPhone']),
        customerEmail: _s(json['customerEmail']),
        customerImage: _s(json['customerImage']),
        governorate: _s(json['governorate']),
        city: _s(json['city']),
        pickupAddress: _s(json['pickupAddress']),
        pickupLatitude: _d(json['pickupLatitude']),
        pickupLongitude: _d(json['pickupLongitude']),
        deliveryAddress: _s(json['deliveryAddress']),
        deliveryLatitude: _d(json['deliveryLatitude']),
        deliveryLongitude: _d(json['deliveryLongitude']),
        distanceKm: _d(json['distanceKm']),
        price: _d(json['price']),
        preferredDate: providerApplicationsDate(json['preferredDate']),
        preferredTime: _s(json['preferredTime']),
        description: _s(json['description']),
        attachmentUrl: _s(json['attachmentUrl']),
        airportName: _s(json['airportName']),
        isToAirport: json['isToAirport'] == null ? null : _b(json['isToAirport']),
        flightTime: _s(json['flightTime']),
        passengers: _ni(json['passengers']),
        luggage: _ni(json['luggage']),
        largeLuggage: _ni(json['largeLuggage']),
        smallLuggage: _ni(json['smallLuggage']),
        isShared: _b(json['isShared']),
        stage: _s(json['stage']),
        stageAr: _s(json['stageAr']),
        accounts: json['accounts'] == null ? 1 : _i(json['accounts']),
        maxAccounts: json['maxAccounts'] == null ? 1 : _i(json['maxAccounts']),
        canPublish: _b(json['canPublish']),
        canRemovePeople: _b(json['canRemovePeople']),
        canMakePrivate: _b(json['canMakePrivate']),
        needsPartnerSoon: _b(json['needsPartnerSoon']),
        people: [
          for (final p in json['people'] is List ? json['people'] as List : const [])
            if (p is Map) WasalnyRidePerson.fromJson(p),
        ],
        status: _s(json['status']) ?? 'pending',
        statusAr: _s(json['statusAr']),
        reason: _s(json['reason']),
        closedBy: _s(json['closedBy']),
        closedAt: providerApplicationsDate(json['closedAt']),
        createdAt: providerApplicationsDate(json['createdAt']),
        autoRejectAt: providerApplicationsDate(json['autoRejectAt']),
      );

  bool get isPending => status == 'pending';
  String get place => [city, governorate].whereType<String>().join('، ');
  String get title => service ?? (isAirport ? 'مشوار المطار' : 'وصلني');
}

/// واحد في مشوار مطار: صاحب الرحلة أو اللي انضم، ببياناته كاملة (المشرف بس اللي بيشوفها).
class WasalnyRidePerson {
  final int userId;
  final bool isOwner;
  final String? name;
  final String? phone;
  final String? email;
  final String? image;
  final int passengers;
  final int luggage;
  final int? largeLuggage;
  final int? smallLuggage;
  final String? flightTime;
  final DateTime? joinedAt;

  /// عنوانه في الرحلة: مكان ركوبه (رايح المطار) أو مكان وصوله (جاي منه).
  final String? address;
  final double? latitude;
  final double? longitude;

  const WasalnyRidePerson({
    required this.userId,
    this.isOwner = false,
    this.name,
    this.phone,
    this.email,
    this.image,
    this.passengers = 1,
    this.luggage = 0,
    this.largeLuggage,
    this.smallLuggage,
    this.flightTime,
    this.joinedAt,
    this.address,
    this.latitude,
    this.longitude,
  });

  factory WasalnyRidePerson.fromJson(Map json) => WasalnyRidePerson(
        userId: _i(json['userId']),
        isOwner: _b(json['isOwner']),
        name: _s(json['name']),
        phone: _s(json['phone']),
        email: _s(json['email']),
        image: _s(json['image']),
        passengers: json['passengers'] == null ? 1 : _i(json['passengers']),
        luggage: _i(json['luggage']),
        largeLuggage: _ni(json['largeLuggage']),
        smallLuggage: _ni(json['smallLuggage']),
        flightTime: _s(json['flightTime']),
        joinedAt: providerApplicationsDate(json['joinedAt']),
        address: _s(json['address']),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
      );

  /// المرافقين والشنط، زي «1 مرافق • شنطة كبيرة 1 + صغيرة 1».
  String get partyText => [
        '${passengers - 1} مرافق',
        if (largeLuggage != null || smallLuggage != null)
          'شنط كبيرة ${largeLuggage ?? 0} + صغيرة ${smallLuggage ?? 0}'
        else
          '$luggage شنط',
      ].join(' • ');
}

/// طلب انضمام مقدم خدمة وصلني (بيانات العربية والرخص).
class WasalnyProviderApplication {
  final int id;
  final int userId;
  final String name;
  final String? phone;
  final String? email;
  final String? governorate;
  final String? city;
  final String? address;
  final DateTime? birthDate;
  final String? profileImageUrl;
  final String? idFrontUrl;
  final String? idBackUrl;
  final String? selfieUrl;
  final String? vehicleType;
  final String? vehicleModel;
  final String? vehiclePlate;
  final String? vehicleImageUrl;
  final String? drivingLicenseUrl;
  final DateTime? drivingLicenseExpiry;
  final String? vehicleLicenseUrl;
  final DateTime? vehicleLicenseExpiry;
  final String status;
  final String? reason;
  final int attempts;
  final DateTime? submittedAt;
  final DateTime? joinedAt;
  final DateTime? decidedAt;
  final String? decidedBy;

  const WasalnyProviderApplication({
    required this.id,
    required this.userId,
    required this.name,
    this.phone,
    this.email,
    this.governorate,
    this.city,
    this.address,
    this.birthDate,
    this.profileImageUrl,
    this.idFrontUrl,
    this.idBackUrl,
    this.selfieUrl,
    this.vehicleType,
    this.vehicleModel,
    this.vehiclePlate,
    this.vehicleImageUrl,
    this.drivingLicenseUrl,
    this.drivingLicenseExpiry,
    this.vehicleLicenseUrl,
    this.vehicleLicenseExpiry,
    required this.status,
    this.reason,
    this.attempts = 1,
    this.submittedAt,
    this.joinedAt,
    this.decidedAt,
    this.decidedBy,
  });

  factory WasalnyProviderApplication.fromJson(Map json) => WasalnyProviderApplication(
        id: _i(json['id']),
        userId: _i(json['userId']),
        name: _s(json['name']) ?? '—',
        phone: _s(json['phone']),
        email: _s(json['email']),
        governorate: _s(json['governorate']),
        city: _s(json['city']),
        address: _s(json['address']),
        birthDate: providerApplicationsDate(json['birthDate']),
        profileImageUrl: _s(json['profileImageUrl']),
        idFrontUrl: _s(json['idFrontUrl']),
        idBackUrl: _s(json['idBackUrl']),
        selfieUrl: _s(json['selfieUrl']),
        vehicleType: _s(json['vehicleType']),
        vehicleModel: _s(json['vehicleModel']),
        vehiclePlate: _s(json['vehiclePlate']),
        vehicleImageUrl: _s(json['vehicleImageUrl']),
        drivingLicenseUrl: _s(json['drivingLicenseUrl']),
        drivingLicenseExpiry: providerApplicationsDate(json['drivingLicenseExpiry']),
        vehicleLicenseUrl: _s(json['vehicleLicenseUrl']),
        vehicleLicenseExpiry: providerApplicationsDate(json['vehicleLicenseExpiry']),
        status: _s(json['status']) ?? 'pending',
        reason: _s(json['reason']),
        attempts: json['attempts'] == null ? 1 : _i(json['attempts']),
        submittedAt: providerApplicationsDate(json['submittedAt']),
        joinedAt: providerApplicationsDate(json['joinedAt']),
        decidedAt: providerApplicationsDate(json['decidedAt']),
        decidedBy: _s(json['decidedBy']),
      );

  bool get isPending => status == 'pending';
  String get place => [city, governorate].whereType<String>().join('، ');

  /// علشان نستخدم نفس حوارات القرار بتاعة طلبات مقدمي الخدمة.
  ProviderApplicationItem toItem() => ProviderApplicationItem(
        id: id,
        name: name,
        phone: phone,
        email: email,
        governorate: governorate,
        city: city,
        idFrontUrl: idFrontUrl,
        idBackUrl: idBackUrl,
        selfieUrl: selfieUrl,
        services: const ['وصلني'],
        status: status,
        reason: reason,
        attempts: attempts,
        submittedAt: submittedAt,
        joinedAt: joinedAt,
        decidedAt: decidedAt,
        decidedBy: decidedBy,
      );
}

class WasalnyRidesStats {
  final int pending;
  final int todayRequests;
  final int cancelledToday;
  final int myCancelledToday;
  final int autoRejectedToday;
  final int pendingProviderApplications;
  final int autoRejectMinutes;

  const WasalnyRidesStats({
    this.pending = 0,
    this.todayRequests = 0,
    this.cancelledToday = 0,
    this.myCancelledToday = 0,
    this.autoRejectedToday = 0,
    this.pendingProviderApplications = 0,
    this.autoRejectMinutes = 60,
  });

  factory WasalnyRidesStats.fromJson(Map json) => WasalnyRidesStats(
        pending: _i(json['pending']),
        todayRequests: _i(json['todayRequests']),
        cancelledToday: _i(json['cancelledToday']),
        myCancelledToday: _i(json['myCancelledToday']),
        autoRejectedToday: _i(json['autoRejectedToday']),
        pendingProviderApplications: _i(json['pendingProviderApplications']),
        autoRejectMinutes: json['autoRejectMinutes'] == null ? 60 : _i(json['autoRejectMinutes']),
      );
}

class WasalnyRidesProfile {
  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? image;
  final String? managerName;
  final String? managerKindAr;
  final String? areasText;
  final DateTime? createdAt;

  const WasalnyRidesProfile({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.image,
    this.managerName,
    this.managerKindAr,
    this.areasText,
    this.createdAt,
  });

  factory WasalnyRidesProfile.fromJson(Map json) => WasalnyRidesProfile(
        id: _i(json['id']),
        name: _s(json['name']) ?? '—',
        email: _s(json['email']),
        phone: _s(json['phone']),
        image: _s(json['image']),
        managerName: _s(json['managerName']),
        managerKindAr: _s(json['managerKindAr']),
        areasText: _s(json['areasText']),
        createdAt: providerApplicationsDate(json['createdAt']),
      );
}

typedef WasalnyPage<T> = ({List<T> items, int total, int pending, int archive});

abstract class WasalnyRidesApi {
  static Map _body(Object? body) {
    if (body is! Map) throw const FormatException('bad response');
    return body;
  }

  static WasalnyPage<T> _page<T>(Object? raw, T Function(Map) parse) {
    final body = _body(raw);
    final data = body['data'];
    final counts = body['counts'];
    return (
      items: data is List ? data.whereType<Map>().map(parse).toList() : <T>[],
      total: _i(body['total']),
      pending: counts is Map ? _i(counts['pending']) : 0,
      archive: counts is Map ? _i(counts['archive']) : 0,
    );
  }

  static Future<WasalnyPage<WasalnyRide>> rides({
    required bool archive,
    String? service,
    String? q,
    int page = 1,
    int pageSize = 30,
  }) async {
    final r = await _api.get<Object>(ApiEndpoints.wasalnyRides, queryParameters: {
      'tab': archive ? 'archive' : 'pending',
      if (service != null) 'service': service,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      'page': page,
      'pageSize': pageSize,
    });
    return _page(r.data, WasalnyRide.fromJson);
  }

  static Future<WasalnyRidesStats> stats() async {
    final r = await _api.get<Object>(ApiEndpoints.wasalnyRidesStats);
    final data = _body(r.data)['data'];
    return data is Map ? WasalnyRidesStats.fromJson(data) : const WasalnyRidesStats();
  }

  static Future<WasalnyRide> ride(int id) async {
    final r = await _api.get<Object>(ApiEndpoints.wasalnyRide(id));
    final data = _body(r.data)['data'];
    if (data is! Map) throw const FormatException('bad ride');
    return WasalnyRide.fromJson(data);
  }

  static Future<String> cancel(int id, String reason) async {
    final r = await _api.post<Object>(ApiEndpoints.wasalnyRideCancel(id), data: {'reason': reason});
    return _s(_body(r.data)['message']) ?? '';
  }

  /// نشر مشوار المطار المشترك لليوزرز في نفس المحافظة.
  static Future<String> publish(int id) async {
    final r = await _api.post<Object>(ApiEndpoints.wasalnyRidePublish(id));
    return _s(_body(r.data)['message']) ?? 'اتنشرت الرحلة';
  }

  /// تحويل رحلة مشتركة محدش انضملها لرحلة فردية.
  static Future<String> makePrivate(int id) async {
    final r = await _api.post<Object>(ApiEndpoints.wasalnyRideMakePrivate(id));
    return _s(_body(r.data)['message']) ?? 'اتحولت رحلة فردية';
  }

  /// شيل حد (صاحب الرحلة أو اللي انضم) من مشوار المطار المشترك، فيرجع يتعرض تاني.
  static Future<String> removePerson(int id, int userId) async {
    final r = await _api.post<Object>(ApiEndpoints.wasalnyRideRemovePerson(id), data: {'userId': userId});
    return _s(_body(r.data)['message']) ?? 'اتشال من الرحلة';
  }

  static Future<WasalnyPage<WasalnyProviderApplication>> applications({
    required bool archive,
    String? q,
    int page = 1,
    int pageSize = 30,
  }) async {
    final r = await _api.get<Object>(ApiEndpoints.wasalnyProviderApplications, queryParameters: {
      'tab': archive ? 'archive' : 'pending',
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      'page': page,
      'pageSize': pageSize,
    });
    return _page(r.data, WasalnyProviderApplication.fromJson);
  }

  static Future<WasalnyProviderApplication> application(int id) async {
    final r = await _api.get<Object>(ApiEndpoints.wasalnyProviderApplication(id));
    final data = _body(r.data)['data'];
    if (data is! Map) throw const FormatException('bad application');
    return WasalnyProviderApplication.fromJson(data);
  }

  static Future<String> decide(int id, String decision, String? reason) async {
    final r = await _api.post<Object>(
      ApiEndpoints.wasalnyProviderDecision(id),
      data: {'decision': decision, 'reason': reason},
    );
    return _s(_body(r.data)['message']) ?? '';
  }

  static Future<String> reopen(int id) async {
    final r = await _api.post<Object>(ApiEndpoints.wasalnyProviderReopen(id));
    return _s(_body(r.data)['message']) ?? '';
  }

  static Future<WasalnyRidesProfile> profile() async {
    final r = await _api.get<Object>(ApiEndpoints.wasalnyProfile);
    final data = _body(r.data)['data'];
    if (data is! Map) throw const FormatException('bad profile');
    return WasalnyRidesProfile.fromJson(data);
  }
}
