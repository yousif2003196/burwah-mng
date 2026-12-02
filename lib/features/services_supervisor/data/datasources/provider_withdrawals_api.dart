import 'package:dio/dio.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';

/// The server's message on a failed call, or [fallback].
String withdrawalErrorMessage(Object error, [String fallback = 'حصل خطأ، حاول تاني']) {
  if (error is DioException) {
    final body = error.response?.data;
    final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    if (message.isNotEmpty) return message;
  }
  return fallback;
}

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
int _int(Object? v, [int fallback = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? fallback;
String _str(Object? v) => v == null ? '' : '$v';
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

/// A provider (captain or service provider) who backed out of a job after being chosen, with his reason.
class ProviderWithdrawalRow {
  ProviderWithdrawalRow.fromJson(Map<String, dynamic> j)
      : id = _int(j['id']),
        requestId = _int(j['requestId']),
        serviceName = _str(j['serviceName']),
        reason = _str(j['reason']),
        wasStarted = j['wasStarted'] == true,
        dueAt = _date(j['dueAt']),
        createdAt = _date(j['createdAt']),
        hoursBeforeDue = _num(j['hoursBeforeDue']),
        status = _str(j['status']),
        fineAmount = _num(j['fineAmount']),
        supervisorNote = _str(j['supervisorNote']),
        providerId = _int(j['providerId']),
        providerName = _str(j['providerName']),
        providerPhone = _str(j['providerPhone']),
        providerWithdrawals = _int(j['providerWithdrawals']),
        providerWithdrawals30Days = _int(j['providerWithdrawals30Days']),
        customerName = _str(j['customerName']);

  final int id;
  final int requestId;
  final String serviceName;
  final String reason;
  final bool wasStarted;
  final DateTime? dueAt;
  final DateTime? createdAt;

  /// How long before the job he backed out (negative: after it was due); null when the job had no time.
  final double? hoursBeforeDue;

  /// pending | fined | waived
  final String status;
  final double? fineAmount;
  final String supervisorNote;
  final int providerId;
  final String providerName;
  final String providerPhone;
  final int providerWithdrawals;
  final int providerWithdrawals30Days;
  final String customerName;
}

class ProviderWithdrawalsPage {
  const ProviderWithdrawalsPage({required this.rows, required this.pending, required this.maxFine});

  final List<ProviderWithdrawalRow> rows;
  final int pending;
  final double maxFine;
}

/// `api/ProviderWithdrawals`: the services supervisor's log of providers who backed out, and fining them.
class ProviderWithdrawalsApi {
  ProviderWithdrawalsApi([ApiConsumer? api]) : _api = api ?? sl<ApiConsumer>(instanceName: 'berwah');

  final ApiConsumer _api;

  Future<ProviderWithdrawalsPage> list(String status) async {
    final response = await _api.get<Object>(ApiEndpoints.providerWithdrawals,
        queryParameters: {'status': status, 'pageSize': 100});
    final body = response.data;
    if (body is! Map) throw const FormatException('bad withdrawals');
    final data = body['data'];
    return ProviderWithdrawalsPage(
      rows: [
        if (data is List)
          for (final r in data)
            if (r is Map<String, dynamic>) ProviderWithdrawalRow.fromJson(r),
      ],
      pending: _int(body['pending']),
      maxFine: _num(body['maxFine']) ?? 5000,
    );
  }

  Future<void> fine(int id, double amount, String note) =>
      _api.post<Object>(ApiEndpoints.providerWithdrawalFine(id), data: {'amount': amount, 'note': note});

  Future<void> waive(int id, String note) =>
      _api.post<Object>(ApiEndpoints.providerWithdrawalWaive(id), data: {'note': note});
}
