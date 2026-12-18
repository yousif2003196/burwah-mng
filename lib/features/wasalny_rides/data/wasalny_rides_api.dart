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
  final bool companionReturns;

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
    this.companionReturns = false,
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
        companionReturns: _b(json['companionReturns']),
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

/// عميل عايز شريك في مشوار المطار.
class SharedRideRequest {
  final int id;
  final String code;
  final int customerId;
  final String customerName;
  final String? customerPhone;
  final String? address;
  final String? flightTime;
  final int passengers;
  final int luggage;
  final bool companionReturns;

  SharedRideRequest.fromJson(Map json)
      : id = _i(json['id']),
        code = _s(json['code']) ?? 'SRV-${json['id']}',
        customerId = _i(json['customerId']),
        customerName = _s(json['customerName']) ?? 'العميل',
        customerPhone = _s(json['customerPhone']),
        address = _s(json['address']),
        flightTime = _s(json['flightTime']),
        passengers = _ni(json['passengers']) ?? 1,
        luggage = _i(json['luggage']),
        companionReturns = _b(json['companionReturns']);
}

/// اللي من مدينة واحدة جوه المجموعة؛ [sameCity] = فيها عميلين أو أكتر (الأولوية).
class SharedRideCity {
  final String? name;
  final bool sameCity;
  final List<SharedRideRequest> requests;

  SharedRideCity.fromJson(Map json)
      : name = _s(json['city']),
        sameCity = _b(json['sameCity']),
        requests = [
          for (final r in json['requests'] is List ? json['requests'] as List : const [])
            if (r is Map) SharedRideRequest.fromJson(r),
        ];
}

/// نفس المطار والاتجاه واليوم والمحافظة.
class SharedRideGroup {
  final String key;

  /// city | governorate | waiting
  final String level;
  final String airportName;
  final bool isToAirport;
  final DateTime? date;
  final String? governorate;
  final int people;
  final List<SharedRideCity> cities;

  SharedRideGroup.fromJson(Map json)
      : key = '${json['key']}',
        level = _s(json['level']) ?? 'waiting',
        airportName = _s(json['airportName']) ?? 'المطار',
        isToAirport = _b(json['isToAirport']),
        date = DateTime.tryParse('${json['preferredDate'] ?? ''}'),
        governorate = _s(json['governorate']),
        people = _i(json['people']),
        cities = [
          for (final c in json['cities'] is List ? json['cities'] as List : const [])
            if (c is Map) SharedRideCity.fromJson(c),
        ];

  List<SharedRideRequest> get requests => [for (final c in cities) ...c.requests];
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

  static Future<List<SharedRideGroup>> sharedGroups() async {
    final r = await _api.get<Object>(ApiEndpoints.wasalnySharedGroups);
    final data = _body(r.data)['data'];
    return data is List ? data.whereType<Map>().map(SharedRideGroup.fromJson).toList() : const [];
  }

  static Future<String> matchShared(List<int> requestIds) async {
    final r = await _api.post<Object>(ApiEndpoints.wasalnySharedMatch, data: {'requestIds': requestIds});
    return _s(_body(r.data)['message']) ?? 'تم التوفيق';
  }

  static Future<String> removeShared(int requestId) async {
    final r = await _api.post<Object>(ApiEndpoints.wasalnySharedRemove(requestId));
    return _s(_body(r.data)['message']) ?? 'اتشال من القايمة';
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
