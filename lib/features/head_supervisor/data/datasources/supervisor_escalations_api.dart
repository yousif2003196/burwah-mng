import 'package:dio/dio.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';

/// A supervisor's escalation to the executive manager, as the server returns
/// it.
class SupervisorEscalationRecord {
  const SupervisorEscalationRecord({
    required this.id,
    required this.department,
    required this.departmentName,
    required this.kind,
    required this.refKey,
    required this.title,
    required this.reason,
    required this.supervisorName,
    required this.status,
    required this.statusText,
    required this.decision,
    required this.decisionNote,
    required this.createdAt,
    required this.decidedAt,
    this.governorate = '',
    this.managerName = '',
    this.decidedByName = '',
    this.adminDecidedByName = '',
  });

  /// مين أخد القرار على التصعيد (مدير تنفيذي أو الأدمن)، ومين من الأدمن حسمه.
  final String decidedByName;
  final String adminDecidedByName;

  /// محافظة المشرف اللي صعّد، ومدير الحركة اللي رفعه للمدير التنفيذي (لو جه عن طريقه).
  final String governorate;
  final String managerName;

  final int id;
  final String department;
  final String departmentName;
  final String kind;
  final String refKey;
  final String title;
  final String reason;
  final String supervisorName;

  /// 0 awaiting the executive manager, 1 resolved, 2 returned to the
  /// supervisor, 3 raised to the admin.
  final int status;
  final String statusText;

  /// resolve / return / escalate_admin (empty while undecided).
  final String decision;
  final String decisionNote;
  final DateTime? createdAt;
  final DateTime? decidedAt;

  bool get pending => status == 0;

  /// Returned to its supervisor with a required reply.
  bool get returned => status == 2;

  /// The merchant id when the escalation is about a merchant (`MER-12` or
  /// `MER-12-TCK-5`).
  int? get merchantId => merchantIdOf(refKey);

  /// The complaint ticket id when the escalation is linked to a complaint
  /// (`TCK-5` or `MER-12-TCK-5`).
  int? get ticketId => ticketIdOf(refKey);

  static int? merchantIdOf(String refKey) => _refPart(refKey, 'MER');
  static int? ticketIdOf(String refKey) => _refPart(refKey, 'TCK');

  /// رقم المنتج لو التصعيد عن منتج تاجر (`MER-12-PRD-40`).
  int? get productId => _refPart(refKey, 'PRD');

  /// رقم طلب السحب لو التصعيد عن طلب سحب (`MER-12-WD-7`).
  int? get withdrawalId => _refPart(refKey, 'WD');

  /// مرجع التصعيد: التاجر و/أو الشكوى أو المنتج أو طلب السحب، أو مرجع عام لو مفيش.
  static String buildRefKey({int? merchantId, int? ticketId, int? productId, int? withdrawalId}) {
    final parts = [
      if (merchantId != null) 'MER-$merchantId',
      if (ticketId != null) 'TCK-$ticketId',
      if (productId != null) 'PRD-$productId',
      if (withdrawalId != null) 'WD-$withdrawalId',
    ];
    return parts.isEmpty
        ? 'MRC-GEN-${DateTime.now().millisecondsSinceEpoch}'
        : parts.join('-');
  }

  static int? _refPart(String refKey, String prefix) {
    final match = RegExp('(?:^|-)$prefix-(\\d+)').firstMatch(refKey.trim());
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  factory SupervisorEscalationRecord.fromJson(Map<String, dynamic> j) {
    DateTime? date(Object? v) {
      final raw = v == null ? '' : '$v'.trim();
      if (raw.isEmpty) return null;
      final zoned = raw.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
      return DateTime.tryParse(zoned ? raw : '${raw}Z')?.toLocal();
    }

    String text(Object? v) => v == null ? '' : '$v'.trim();
    int number(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    return SupervisorEscalationRecord(
      id: number(j['id']),
      department: text(j['department']),
      departmentName: text(j['departmentName']),
      kind: text(j['kind']),
      refKey: text(j['refKey']),
      title: text(j['title']),
      reason: text(j['reason']),
      supervisorName: text(j['supervisorName']),
      status: number(j['status']),
      statusText: text(j['statusText']),
      decision: text(j['decision']),
      decisionNote: text(j['decisionNote']),
      createdAt: date(j['createdAt']),
      decidedAt: date(j['decidedAt']),
      governorate: text(j['governorate']),
      managerName: text(j['managerName']),
      decidedByName: text(j['decidedByName']),
      adminDecidedByName: text(j['adminDecidedByName']),
    );
  }
}

/// A server rejection with its Arabic message.
class SupervisorEscalationRejection implements Exception {
  const SupervisorEscalationRejection(this.message);
  final String message;
  @override
  String toString() => message;
}

/// `api/SupervisorEscalations`: supervisors escalate and follow up, the head of
/// supervisors decides.
class SupervisorEscalationsApi {
  SupervisorEscalationsApi({required this.apiConsumer});

  final ApiConsumer apiConsumer;

  static const _supervisorRoles = {
    'SupervisorForAd',
    'SupervisorForMerchant',
    'SupervisorForServices',
    'SupervisorUsed',
    'SupervisorForWasalny',
  };

  /// The supervisor is signed in with a real server account (not the local demo
  /// mode).
  static bool get supervisorCanUse =>
      AuthSession.isSignedIn && _supervisorRoles.contains(AuthSession.backendRole);

  static bool get headCanUse =>
      AuthSession.isSignedIn &&
      const {'BossOfSupervisor', 'Admin'}.contains(AuthSession.backendRole);

  Future<SupervisorEscalationRecord> create({
    required String kind,
    required String refKey,
    required String title,
    required String reason,
  }) async {
    final response = await _send(() => apiConsumer.post<Object>(
          ApiEndpoints.supervisorEscalations,
          data: {'kind': kind, 'refKey': refKey, 'title': title, 'reason': reason},
        ));
    return SupervisorEscalationRecord.fromJson(_map(_map(response.data)['data']));
  }

  Future<List<SupervisorEscalationRecord>> mine() =>
      _list(ApiEndpoints.mySupervisorEscalations);

  /// Executive manager: pending items only by default.
  /// Executive manager: pending items only by default.
  Future<List<SupervisorEscalationRecord>> pending() =>
      _list(ApiEndpoints.supervisorEscalations);

  /// [decision] = resolve / return / escalate_admin. Returns the server
  /// message.
  Future<String> decide(int id, {required String decision, required String note}) async {
    final response = await _send(() => apiConsumer.post<Object>(
          ApiEndpoints.decideSupervisorEscalation(id),
          data: {'decision': decision, 'note': note},
        ));
    return '${_map(response.data)['message'] ?? ''}'.trim();
  }

  Future<List<SupervisorEscalationRecord>> _list(String path) async {
    final response = await _send(() => apiConsumer.get<Object>(path));
    final data = _map(response.data)['data'];
    if (data is! List) return const [];
    return [
      for (final row in data)
        if (row is Map) SupervisorEscalationRecord.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<Response<Object>> _send(Future<Response<Object>> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
      if (message.isNotEmpty) throw SupervisorEscalationRejection(message);
      rethrow;
    }
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
}
