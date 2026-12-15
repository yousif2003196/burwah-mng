import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/ops_api.dart';

typedef Json = Map<String, dynamic>;
typedef TmResult<T> = Future<Either<Failure, T>>;

/// A place filter for the traffic manager. He is not tied to a governorate:
/// his supervisors can be anywhere, and city ids repeat between governorates,
/// so the screens keep one int per place: `governorateId * 10000 + cityId`
/// (cityId 0 = the whole governorate). [split] turns it back into the
/// `governorateId` / `cityId` query parameters the server takes.
class TmPlace {
  static const _factor = 10000;

  static int key(int governorateId, [int cityId = 0]) => governorateId * _factor + cityId;

  static ({int? governorateId, int? cityId}) split(int? key) {
    if (key == null) return (governorateId: null, cityId: null);
    if (key < _factor) return (governorateId: null, cityId: key);
    // Same decoding as the server's SupervisorAreas: city ids carry their
    // governorate (governorate * 1000 + n), so a city key is governorate * 11000 + n.
    if (key % _factor == 0) return (governorateId: key ~/ _factor, cityId: null);
    final governorate = key ~/ (_factor + 1000);
    return (governorateId: governorate, cityId: key - governorate * _factor);
  }

  static Map<String, Object?> query(int? key) {
    final p = split(key);
    return {'governorateId': p.governorateId, 'cityId': p.cityId};
  }
}

/// Traffic manager (SupervisorOfGovernorate) endpoints, `api/TrafficManager/*`.
/// Every `cityId` argument here is a [TmPlace] key.
/// Every read returns the server's `data` as JSON; screens read it with the
/// `json_read` helpers. Actions return the server message in [OpsResult].
class TrafficManagerApi {
  TrafficManagerApi(this._api);

  final OpsApi _api;
  static const _base = 'api/TrafficManager';

  TmResult<Json> _obj(String path, [Map<String, Object?>? query]) =>
      OpsApi.guard(() async => asJson(await _api.get('$_base/$path', query: query)));

  TmResult<List<Json>> _list(String path, [Map<String, Object?>? query]) =>
      OpsApi.guard(() async => asJsonList(await _api.get('$_base/$path', query: query)));

  TmResult<OpsResult> _post(String path, [Object? body]) =>
      OpsApi.guard(() => _api.post('$_base/$path', body));

  // Home, flow, requests and decisions.
  TmResult<Json> home({int? cityId, int? supervisorId}) =>
      _obj('home', {...TmPlace.query(cityId), 'supervisorId': supervisorId});

  /// Flowchart per department; each node carries `supervisorsList` with every
  /// supervisor's numbers. [supervisorId] narrows the whole chart to one.
  TmResult<Json> flow({int? cityId, String? type, int? supervisorId}) =>
      _obj('flow', {...TmPlace.query(cityId), 'type': type, 'supervisorId': supervisorId});

  /// Every action of the manager's supervisors (approved / held / rejected /
  /// deleted / other), newest first, 50 a page.
  TmResult<Json> activity({
    String? outcome,
    String? type,
    int? supervisorId,
    int? cityId,
    int days = 7,
    String? search,
    int page = 1,
  }) =>
      _obj('activity', {
        'outcome': outcome,
        'type': type,
        'supervisorId': supervisorId,
        ...TmPlace.query(cityId),
        'days': days,
        'search': search,
        'page': page,
      });

  /// tab: waiting | decided. kind: products | used | services | merchants.
  /// [managerId]: الأدمن بس، يقصر القايمة على مشرفين مدير حركة واحد (من غيره = كل المشرفين).
  TmResult<Json> requests({String tab = 'waiting', String? kind, String? status, int? cityId, String? search, int? managerId}) =>
      _obj('requests', {
        'tab': tab,
        'kind': kind,
        'status': status,
        ...TmPlace.query(cityId),
        'search': search,
        'managerId': managerId,
      });

  /// الأدمن: قرارات كل مديرين الحركة (أو [managerId] بس)، وكل قرار فيه managerName.
  TmResult<Json> decisions({String? status, String? kind, int? cityId, String? search, int? managerId}) =>
      _obj('decisions', {'status': status, 'kind': kind, ...TmPlace.query(cityId), 'search': search, 'managerId': managerId});

  /// الأدمن بس: نظرة عامة على كل مديرين الحركة مع بعض. {days, totals{...}, flow{pendingAtSupervisors,
  /// pendingBySub[], supervisorsDecisions{approved,held,rejected,deleted}, waitingForManagers, waitingForExecutive,
  /// managerDecisions{total,confirm,accept,reject,redirect}, adminDecisions, escalationsAtManagers,
  /// escalationsAtExecutive, escalationsAtAdmin}, byType[], workflowTrend[], managers[{id (null = تبع المدير
  /// التنفيذي), name, online, supervisors, pendingAtSupervisors, waitingForManager, managerDecisions, ...}]}.
  TmResult<Json> managersOverview() => _obj('managers-overview');

  TmResult<List<Json>> redirectCandidates({required String kind, int? excludeId}) =>
      _list('redirect-candidates', {'kind': kind, 'excludeId': excludeId});

  /// action: confirm | accept | reject | redirect.
  TmResult<OpsResult> override(String kind, int id, {required String action, int? targetSupervisorId, String? note}) =>
      _post('requests/$kind/$id/override', {'action': action, 'targetSupervisorId': targetSupervisorId, 'note': note});

  // Supervisors.
  /// status: all | active | suspended | undistributed.
  TmResult<Json> supervisors({String? type, int? cityId, String? status, String? q}) =>
      _obj('supervisors', {'type': type, ...TmPlace.query(cityId), 'status': status, 'q': q});
  TmResult<Json> supervisor(int id) => _obj('supervisors/$id');
  /// outcome: approved | held | rejected | deleted | other (null = all).
  TmResult<Json> supervisorLog(int id, {int page = 1, String? outcome}) =>
      _obj('supervisors/$id/log', {'page': page, 'outcome': outcome});

  /// Work reports. Every supervisor with what is waiting for his own decision
  /// now: {total, byType{type:n}, supervisors[{id,name,image,type,typeAr,
  /// governorate,suspended,distributed,pending,bySub{sub:n},oldestSince,over24h}]}.
  /// [managerId]: the admin (no scope) narrows the list to one traffic
  /// manager's supervisors; without it the admin sees every supervisor.
  TmResult<Json> pendingWork({String? type, int? cityId, int? managerId}) =>
      _obj('pending-work', {'type': type, ...TmPlace.query(cityId), 'managerId': managerId});

  /// One supervisor's work report. status: pending (waiting for him now) |
  /// approved | held | rejected | deleted | other | all (his decisions in the
  /// last [days]). {supervisor, days, counts{pending,approved,held,rejected,
  /// deleted,other}, approveRate, rejectRate, oldestPendingSince,
  /// pendingBySub[{sub,subAr,count}], byKind[...], total, page, hasMore, items}.
  /// Pending items: {kind,kindAr,sub,subAr,id,title,owner,price,note,city{name},
  /// since,waitingHours}; decided items are activity lines.
  TmResult<Json> supervisorWork(int id, {String status = 'pending', int days = 30, int page = 1, String? search}) =>
      _obj('supervisors/$id/work', {'status': status, 'days': days, 'page': page, 'search': search});

  /// A courier join request in the area of one of his couriers supervisors
  /// (view only): same shape as `CouriersSupervisor/applications/{id}`.
  TmResult<Json> courier(int id) => _obj('couriers/$id');

  TmResult<OpsResult> createSupervisor({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    required String type,
    required int governorateId,
    required List<int> cityIds,
    required List<String> permissions,
    List<int> extraAreas = const [],
    bool allowShared = false,
  }) =>
      _post('supervisors', {
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'phone': phone,
        'password': password,
        'type': type,
        'governorateId': governorateId,
        'cityIds': cityIds,
        'permissions': permissions,
        'extraAreas': extraAreas,
        'allowShared': allowShared,
      });

  /// A supervisor add request with the supervisor's full data (name, phone, email, the password the manager sets,
  /// area and permissions). The server checks it all now (like creating the account) and keeps the password hashed;
  /// the account is created as it is when the executive manager approves. A shared city comes back as
  /// SharedCityFailure (send again with [allowShared]).
  TmResult<OpsResult> requestSupervisor({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String type,
    int? governorateId,
    List<int> cityIds = const [],
    required List<String> permissions,
    List<int> extraAreas = const [],
    bool allowShared = false,
    String? note,
    int? managerId,
  }) =>
      _post('supervisors/add-requests', {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
        'type': type,
        'governorateId': governorateId,
        'cityIds': cityIds,
        'permissions': permissions,
        'extraAreas': extraAreas,
        'allowShared': allowShared,
        'note': note,
        // الأدمن بس: مدير الحركة اللي المشرف هيبقى تحته (null = تبع المدير التنفيذي). السيرفر بينشئ الحساب على طول.
        'managerId': managerId,
      });

  /// الأدمن بس: كل مديرين الحركة (عشان يختار المشرف الجديد تحت مين) {id,name,kind,kindAr,allowedTypes,...}.
  TmResult<List<Json>> trafficManagersForAdmin() =>
      OpsApi.guard(() async => asJsonList(await _api.get('api/BossOfSupervisor/traffic-managers')));

  /// Supervisor add requests to the executive manager (the traffic manager no
  /// longer creates accounts). [{id,type,typeAr,areaKeys,areasText,note,status,
  /// decisionNote,createdSupervisorId,createdAt,decidedAt}].
  TmResult<List<Json>> addRequests() => _list('supervisors/add-requests');

  /// type: one of his allowed types; [areaKeys]: suggested areas inside his scope.
  TmResult<OpsResult> createAddRequest({required String type, List<int> areaKeys = const [], String? note}) =>
      _post('supervisors/add-requests', {'type': type, 'areaKeys': areaKeys, 'note': note});

  TmResult<OpsResult> cancelAddRequest(int id) => _post('supervisors/add-requests/$id/cancel');

  /// [governorateId] = the supervisor's governorate (his own; null keeps it).
  /// [extraAreas] = cities / whole governorates outside it (`AreaKey`); null keeps the saved ones.
  /// [allowShared]: the manager agreed to put him in cities that already have
  /// a supervisor of his type (otherwise those come back as SharedCityFailure).
  TmResult<OpsResult> updateScope(int id,
          {int? governorateId,
          required List<int> cityIds,
          required List<String> permissions,
          List<int>? extraAreas,
          bool allowShared = false}) =>
      OpsApi.guard(() => _api.put('$_base/supervisors/$id/scope', {
            'governorateId': governorateId,
            'cityIds': cityIds,
            'permissions': permissions,
            if (extraAreas != null) 'extraAreas': extraAreas,
            'allowShared': allowShared,
          }));
  TmResult<OpsResult> setPassword(int id, String newPassword, {bool logoutAll = true}) =>
      _post('supervisors/$id/password', {'newPassword': newPassword, 'logoutAll': logoutAll});
  TmResult<OpsResult> logoutAll(int id) => _post('supervisors/$id/logout-all');
  TmResult<OpsResult> suspend(int id, {String? duration, String? message}) =>
      _post('supervisors/$id/suspend', {'duration': duration, 'message': message});
  TmResult<OpsResult> reactivate(int id) => _post('supervisors/$id/reactivate');
  TmResult<OpsResult> deleteRequest(int id, String reason) => _post('supervisors/$id/delete-request', {'reason': reason});
  TmResult<OpsResult> message(int id, {required String title, required String message}) =>
      _post('supervisors/$id/message', {'title': title, 'message': message});

  /// {governorateId, governorate, governorateEn, cities[{id,name,nameEn,supervisors,byType}],
  ///  governorates[{id,ar,en,supervisors}], areas[{governorateId,governorate,governorateEn,supervisors,allCities,cities}]}
  /// The cities are those of [governorateId] (default: where most of his supervisors are).
  TmResult<Json> cities({int? governorateId}) => _obj('cities', {'governorateId': governorateId});
  TmResult<Json> profile() => _obj('profile');
  TmResult<Json> audit({int page = 1, String? q}) => _obj('audit', {'page': page, 'q': q});

  // Complaints and escalations.
  /// tab: against | escalations. status: open | closed | all.
  TmResult<Json> complaints({String tab = 'against', String status = 'open'}) =>
      _obj('complaints', {'tab': tab, 'status': status});

  /// action: reply | summon | resolve | forward.
  TmResult<OpsResult> complaintAction(int id, String action, String message) =>
      _post('complaints/$id/$action', {'message': message});

  /// action: reply | resolve | return | forward.
  TmResult<OpsResult> escalationAction(int id, String action, String message) =>
      _post('escalations/$id/$action', {'message': message});

  /// target: all | type | city | supervisors.
  TmResult<OpsResult> broadcast({
    required String target,
    String? type,
    int? cityId,
    List<int>? supervisorIds,
    required String title,
    required String message,
  }) =>
      _post('broadcast', {
        'target': target,
        'type': type,
        ...TmPlace.query(cityId),
        'supervisorIds': supervisorIds,
        'title': title,
        'message': message,
      });
  TmResult<List<Json>> broadcastHistory() => _list('broadcast/history');

  /// [managerId]: الأدمن بس (من غيره = كل مشرفين المناديب في التطبيق).
  TmResult<Json> couriersSupervisors({int? managerId}) => _obj('couriers-supervisors', {'managerId': managerId});
}
