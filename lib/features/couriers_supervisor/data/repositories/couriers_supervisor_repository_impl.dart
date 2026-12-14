import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/couriers_supervisor/data/datasources/couriers_supervisor_api_data_source.dart';
import 'package:barwah_app/features/couriers_supervisor/data/models/couriers_models.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/repositories/couriers_supervisor_repository.dart';

class CouriersSupervisorRepositoryImpl implements CouriersSupervisorRepository {
  CouriersSupervisorRepositoryImpl(this.ds);

  final CouriersSupervisorApiDataSource ds;

  Future<Either<Failure, T>> _read<T>(Future<Object?> Function() call, T Function(Map<String, dynamic>) parse) =>
      OpsApi.guard(() async => parse(asJson(await call())));

  Future<Either<Failure, List<T>>> _list<T>(Future<Object?> Function() call, T Function(Map<String, dynamic>) parse) =>
      OpsApi.guard(() async => asJsonList(await call()).map(parse).toList());

  Future<Either<Failure, String>> _act(Future<OpsResult> Function() call) =>
      OpsApi.guard(() async => (await call()).message);

  @override
  Future<Either<Failure, ApplicationStats>> applicationStats() => _read(ds.applicationStats, CouriersModels.stats);

  @override
  Future<Either<Failure, ApplicationsPage>> applications({required String status, String? query, int page = 1}) =>
      _read(() => ds.applications(status, query, page), CouriersModels.applications);

  @override
  Future<Either<Failure, ApplicationDetails>> application(int id) => _read(() => ds.application(id), CouriersModels.details);

  @override
  Future<Either<Failure, String>> accept(int id) => _act(() => ds.accept(id));

  @override
  Future<Either<Failure, String>> decide(int id,
          {required bool reject, required List<String> reasons, required List<String> docsToReupload, required String message, bool complete = false}) =>
      _act(() => ds.decide(id, {
            'kind': reject ? 'reject' : complete ? 'complete' : 'hold',
            'reasons': reasons,
            'docsToReupload': docsToReupload,
            'message': message,
          }));

  @override
  Future<Either<Failure, String>> reopen(int id) => _act(() => ds.reopen(id));

  @override
  Future<Either<Failure, List<ExpiringDocument>>> expiringDocuments(String filter) =>
      _list(() => ds.expiring(filter), CouriersModels.expiring);

  @override
  Future<Either<Failure, String>> sendDocAlert({List<int> courierIds = const [], bool all = false}) =>
      _act(() => ds.alert(courierIds, all));

  @override
  Future<Either<Failure, String>> suspendUntilRenewal(int courierId, String docKey) =>
      _act(() => ds.suspendUntilRenewal(courierId, docKey));

  @override
  Future<Either<Failure, String>> setDocumentDate(int courierId, String docKey, DateTime date) =>
      _act(() => ds.setDocumentDate(courierId, docKey, date));

  @override
  Future<Either<Failure, LiveSnapshot>> live({int? cityId}) => _read(() => ds.live(cityId), CouriersModels.live);

  @override
  Future<Either<Failure, CourierProfile>> courier(int id) => _read(() => ds.courier(id), CouriersModels.courier);

  @override
  Future<Either<Failure, ({List<CourierTrip> items, bool hasMore})>> trips(int id, {int page = 1}) => _read(
        () => ds.trips(id, page),
        (j) => (
          items: asJsonList(j['items']).map(CouriersModels.trip).toList(),
          hasMore: j['hasMore'] == true,
        ),
      );

  @override
  Future<Either<Failure, String>> suspend(int id,
          {required String duration, required String reason, required String message, required String activeOrder}) =>
      _act(() => ds.suspend(id, {'duration': duration, 'reason': reason, 'message': message, 'activeOrder': activeOrder}));

  @override
  Future<Either<Failure, String>> unsuspend(int id) => _act(() => ds.unsuspend(id));

  @override
  Future<Either<Failure, String>> saveZone(int id, CourierZone zone) => _act(() => ds.saveZone(id, zone.toJson()));

  @override
  Future<Either<Failure, String>> clearZone(int id) => _act(() => ds.clearZone(id));

  @override
  Future<Either<Failure, String>> collectCash(int id, {required double received, String? note}) =>
      _act(() => ds.collect(id, received, note));

  @override
  Future<Either<Failure, String>> cancelTrip(int orderId,
          {required List<String> reasons, required String details, required bool notifyCustomer, required String next, int? reassignTo}) =>
      _act(() => ds.cancelTrip(orderId, {
            'reasons': reasons,
            'details': details,
            'notifyCustomer': notifyCustomer,
            'next': next,
            'reassignTo': reassignTo,
          }));

  @override
  Future<Either<Failure, List<AssignOrder>>> assignOrders({required String filter, int? cityId}) =>
      _list(() => ds.assignOrders(filter, cityId), CouriersModels.assignOrder);

  @override
  Future<Either<Failure, List<AssignCandidate>>> candidates(int orderId) =>
      _list(() => ds.candidates(orderId), CouriersModels.candidate);

  @override
  Future<Either<Failure, String>> assign(int orderId, int courierId) => _act(() => ds.assign(orderId, courierId));

  @override
  Future<Either<Failure, String>> cancelAssignment(int assignmentId) => _act(() => ds.cancelAssignment(assignmentId));

  @override
  Future<Either<Failure, TicketsPage>> tickets(String status) => _read(() => ds.tickets(status), CouriersModels.tickets);

  @override
  Future<Either<Failure, String>> replyTicket(int id, String message) => _act(() => ds.ticketAction(id, 'reply', message));

  @override
  Future<Either<Failure, String>> escalateTicket(int id, String message) =>
      _act(() => ds.ticketAction(id, 'escalate', message));

  @override
  Future<Either<Failure, String>> resolveTicket(int id, String message) =>
      _act(() => ds.ticketAction(id, 'resolve', message));

  @override
  Future<Either<Failure, String>> broadcast({required String target, int? cityId, required String title, required String message}) =>
      _act(() => ds.broadcast({'target': target, 'cityId': cityId, 'title': title, 'message': message}));

  @override
  Future<Either<Failure, CouriersSupervisorProfile>> profile() => _read(ds.profile, CouriersModels.profile);

  @override
  Future<Either<Failure, CustodyOverview>> custody() => _read(ds.custody, CouriersModels.custody);

  @override
  Future<Either<Failure, String>> deposit(
          {required double amount, required DateTime date, required String reference, required String filePath, required String fileName}) =>
      _act(() => ds.deposit(amount, date, reference, filePath, fileName));

  @override
  Future<Either<Failure, HandoverRequestsPage>> handoverRequests({String status = 'pending'}) =>
      _read(() => ds.handoverRequests(status), CouriersModels.handoverRequests);

  @override
  Future<Either<Failure, String>> confirmHandover(int id, {double? received, String? note}) =>
      _act(() => ds.confirmHandover(id, received, note));

  @override
  Future<Either<Failure, String>> rejectHandover(int id, String reason) => _act(() => ds.rejectHandover(id, reason));

  @override
  Future<Either<Failure, CashLimits>> cashLimits() => _read(ds.cashLimits, CouriersModels.cashLimits);

  @override
  Future<Either<Failure, DecisionsPage>> decisions({String? type, int? supervisorId, int page = 1}) =>
      _read(() => ds.decisions(type, supervisorId, page), CouriersModels.decisions);
}
