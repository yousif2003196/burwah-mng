import 'package:dio/dio.dart';

import 'package:barwah_app/core/network/ops_api.dart';

/// Raw calls to `api/CouriersSupervisor/*`. Returns the response `data` (or
/// the action result); errors surface as [DioException] and the repository
/// maps them.
class CouriersSupervisorApiDataSource {
  CouriersSupervisorApiDataSource(this.api);

  final OpsApi api;

  static const _base = 'api/CouriersSupervisor';

  Future<Object?> applicationStats() => api.get('$_base/applications/stats');
  Future<Object?> applications(String status, String? q, int page) =>
      api.get('$_base/applications', query: {'status': status, 'q': q, 'page': page, 'pageSize': 30});
  Future<Object?> application(int id) => api.get('$_base/applications/$id');
  Future<OpsResult> accept(int id) => api.post('$_base/applications/$id/accept');
  Future<OpsResult> decide(int id, Map<String, Object?> body) => api.post('$_base/applications/$id/decision', body);
  Future<OpsResult> reopen(int id) => api.post('$_base/applications/$id/reopen');

  Future<Object?> expiring(String filter) => api.get('$_base/documents/expiring', query: {'filter': filter});
  Future<OpsResult> alert(List<int> ids, bool all) => api.post('$_base/documents/alert', {'courierIds': ids, 'all': all});
  Future<OpsResult> suspendUntilRenewal(int id, String docKey) =>
      api.post('$_base/couriers/$id/suspend-until-renewal', {'docKey': docKey});

  /// The supervisor sets or corrects a document's date from its picture.
  Future<OpsResult> setDocumentDate(int id, String docKey, DateTime date) =>
      api.put('$_base/couriers/$id/documents/$docKey/date', {'date': _day(date)});

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<Object?> live(int? cityId) => api.get('$_base/live', query: {'cityId': cityId});
  Future<Object?> courier(int id) => api.get('$_base/couriers/$id');
  Future<Object?> trips(int id, int page) => api.get('$_base/couriers/$id/trips', query: {'page': page});
  Future<OpsResult> suspend(int id, Map<String, Object?> body) => api.post('$_base/couriers/$id/suspend', body);
  Future<OpsResult> unsuspend(int id) => api.post('$_base/couriers/$id/unsuspend');
  Future<OpsResult> saveZone(int id, Map<String, Object?> zone) => api.put('$_base/couriers/$id/zone', zone);
  Future<OpsResult> clearZone(int id) => api.delete('$_base/couriers/$id/zone');
  Future<OpsResult> collect(int id, double received, String? note) =>
      api.post('$_base/couriers/$id/cash/collect', {'receivedAmount': received, 'note': note});
  Future<OpsResult> cancelTrip(int orderId, Map<String, Object?> body) => api.post('$_base/orders/$orderId/cancel-trip', body);

  Future<Object?> assignOrders(String filter, int? cityId) =>
      api.get('$_base/assign/orders', query: {'filter': filter, 'cityId': cityId});
  Future<Object?> candidates(int orderId) => api.get('$_base/assign/orders/$orderId/couriers');
  Future<OpsResult> assign(int orderId, int courierId) => api.post('$_base/assign/orders/$orderId', {'courierId': courierId});
  Future<OpsResult> cancelAssignment(int id) => api.post('$_base/assign/$id/cancel');

  Future<Object?> tickets(String status) => api.get('$_base/tickets', query: {'status': status});
  Future<OpsResult> ticketAction(int id, String action, String message) =>
      api.post('$_base/tickets/$id/$action', {'message': message});
  Future<OpsResult> broadcast(Map<String, Object?> body) => api.post('$_base/broadcast', body);

  Future<Object?> profile() => api.get('$_base/profile');
  Future<Object?> custody() => api.get('$_base/custody');
  Future<OpsResult> deposit(double amount, DateTime date, String reference, String filePath, String fileName) async {
    final form = FormData.fromMap({
      'amount': amount.toString(),
      'depositDate': date.toUtc().toIso8601String(),
      'referenceNumber': reference,
      'receipt': await MultipartFile.fromFile(
        filePath,
        filename: fileName,
        contentType: fileName.toLowerCase().endsWith('.pdf')
            ? DioMediaType('application', 'pdf')
            : DioMediaType('image', fileName.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'),
      ),
    });
    return api.post('$_base/custody/deposits', form);
  }

  /// Custody hand-over requests the couriers sent: status pending / history.
  Future<Object?> handoverRequests(String status) =>
      api.get('$_base/custody/handover-requests', query: {'status': status});
  Future<OpsResult> confirmHandover(int id, double? received, String? note) =>
      api.post('$_base/custody/handover-requests/$id/confirm', {'receivedAmount': received, 'note': note});
  Future<OpsResult> rejectHandover(int id, String reason) =>
      api.post('$_base/custody/handover-requests/$id/reject', {'reason': reason});

  Future<Object?> cashLimits() => api.get('$_base/cash-limits');
  Future<Object?> decisions(String? type, int? supervisorId, int page) =>
      api.get('$_base/decisions', query: {'type': type, 'supervisorId': supervisorId, 'page': page});
}
