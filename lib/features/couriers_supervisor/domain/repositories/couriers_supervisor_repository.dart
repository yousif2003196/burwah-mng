import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';

/// Couriers supervisor operations (`api/CouriersSupervisor`). Actions return
/// the server's message.
abstract class CouriersSupervisorRepository {
  // Join requests
  Future<Either<Failure, ApplicationStats>> applicationStats();
  Future<Either<Failure, ApplicationsPage>> applications({required String status, String? query, int page = 1});
  Future<Either<Failure, ApplicationDetails>> application(int id);
  Future<Either<Failure, String>> accept(int id);
  /// [complete]: a hold that asks the courier to complete missing data (kind «complete»).
  Future<Either<Failure, String>> decide(int id, {required bool reject, required List<String> reasons, required List<String> docsToReupload, required String message, bool complete = false});
  Future<Either<Failure, String>> reopen(int id);

  // Documents
  Future<Either<Failure, List<ExpiringDocument>>> expiringDocuments(String filter);
  Future<Either<Failure, String>> sendDocAlert({List<int> courierIds = const [], bool all = false});
  Future<Either<Failure, String>> suspendUntilRenewal(int courierId, String docKey);
  Future<Either<Failure, String>> setDocumentDate(int courierId, String docKey, DateTime date);

  // Live tracking and courier profile
  Future<Either<Failure, LiveSnapshot>> live({int? cityId});
  Future<Either<Failure, CourierProfile>> courier(int id);
  Future<Either<Failure, ({List<CourierTrip> items, bool hasMore})>> trips(int id, {int page = 1});
  Future<Either<Failure, String>> suspend(int id, {required String duration, required String reason, required String message, required String activeOrder});
  Future<Either<Failure, String>> unsuspend(int id);
  Future<Either<Failure, String>> saveZone(int id, CourierZone zone);
  Future<Either<Failure, String>> clearZone(int id);
  Future<Either<Failure, String>> collectCash(int id, {required double received, String? note});
  Future<Either<Failure, String>> cancelTrip(int orderId, {required List<String> reasons, required String details, required bool notifyCustomer, required String next, int? reassignTo});

  // Assignment
  Future<Either<Failure, List<AssignOrder>>> assignOrders({required String filter, int? cityId});
  Future<Either<Failure, List<AssignCandidate>>> candidates(int orderId);
  Future<Either<Failure, String>> assign(int orderId, int courierId);
  Future<Either<Failure, String>> cancelAssignment(int assignmentId);

  // Support
  Future<Either<Failure, TicketsPage>> tickets(String status);
  Future<Either<Failure, String>> replyTicket(int id, String message);
  Future<Either<Failure, String>> escalateTicket(int id, String message);
  Future<Either<Failure, String>> resolveTicket(int id, String message);
  Future<Either<Failure, String>> broadcast({required String target, int? cityId, required String title, required String message});

  // Account, custody and limits
  Future<Either<Failure, CouriersSupervisorProfile>> profile();
  Future<Either<Failure, CustodyOverview>> custody();
  Future<Either<Failure, String>> deposit({required double amount, required DateTime date, required String reference, required String filePath, required String fileName});
  Future<Either<Failure, HandoverRequestsPage>> handoverRequests({String status = 'pending'});
  Future<Either<Failure, String>> confirmHandover(int id, {double? received, String? note});
  Future<Either<Failure, String>> rejectHandover(int id, String reason);
  Future<Either<Failure, CashLimits>> cashLimits();
  Future<Either<Failure, DecisionsPage>> decisions({String? type, int? supervisorId, int page = 1});
}
