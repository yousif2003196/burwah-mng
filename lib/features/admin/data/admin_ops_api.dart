import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';

typedef AdminJson = Map<String, dynamic>;

/// تفاصيل تصعيد + سجله (`GET api/Admin/escalations/{id}`).
typedef AdminEscalationDetails = ({AdminJson row, List<AdminJson> history});

/// عميل شغل المدير العام في تاب «القرارات» وتاب «الفريق» (المرحلة 5):
/// - التصعيدات من السيرفر `api/Admin/escalations` (قرار نهائي / رجوع للمدير التنفيذي / رجوع للمشرف / إسناد لمشرف تاني).
/// - مديرين الحركة `api/BossOfSupervisor/traffic-managers` وقراراتهم `oversight/tm-decisions`.
/// - الحذف النهائي لأي منتج `api/Admin/products/{id}/delete`.
/// بيتعمل محليًا بـ `AdminOpsApi(sl<OpsApi>())` (مش متسجل في DI).
class AdminOpsApi {
  AdminOpsApi(this.api);

  final OpsApi api;

  static const _esc = 'api/Admin/escalations';
  static const _tm = 'api/BossOfSupervisor/traffic-managers';
  static const _oversight = 'api/BossOfSupervisor/oversight';

  // ───────────────────────── التصعيدات ─────────────────────────

  /// [status]: pending (مستني قرار الأدمن) | open (لسه متحسمش عند أي حد) | decided (الأدمن قرر فيها) | all.
  Future<Either<Failure, List<AdminJson>>> escalations({String status = 'pending', String? department}) =>
      OpsApi.guard(() async => asJsonList(await api.get(_esc, query: {'status': status, 'department': department})));

  /// {awaitingAdmin, atHead, atManagers, assigned, decidedByAdmin, resolvedLast30Days}
  Future<Either<Failure, AdminJson>> escalationsSummary() =>
      OpsApi.guard(() async => asJson(await api.get('$_esc/summary')));

  /// `history` بييجي جنب `data` فبنقرا الرد كله.
  Future<Either<Failure, AdminEscalationDetails>> escalation(int id) => OpsApi.guard(() async {
        final response = await api.apiConsumer.get<Object?>('$_esc/$id');
        final body = asJson(response.data);
        return (row: asJson(body['data']), history: asJsonList(body['history']));
      });

  /// [decision]: resolve (حسم نهائي) | return_head (يرجع للمدير التنفيذي يكمل فيه).
  Future<AdminActionResult> decideEscalation(int id, {required String decision, String note = ''}) =>
      _act(() => api.post('$_esc/$id/decide', {'decision': decision, 'note': note.trim()}));

  /// [supervisorId] = null: يرجع للمشرف اللي صعّده.
  Future<AdminActionResult> reassignEscalation(int id, {int? supervisorId, String note = ''}) =>
      _act(() => api.post('$_esc/$id/reassign', {'supervisorId': supervisorId, 'note': note.trim()}));

  /// المشرفين ومديرين الحركة الشغالين: {id,name,phone,governorate,role,isTrafficManager,sameDepartment,openCount}.
  Future<Either<Failure, List<AdminJson>>> escalationAssignees({String q = '', String? department}) =>
      OpsApi.guard(() async =>
          asJsonList(await api.get('$_esc/assignees', query: {'q': q.trim(), 'department': department})));

  // ───────────────────────── الفريق ─────────────────────────

  /// مديرين الحركة: {id,name,email,phone,kindAr,managerAreas,governorate,isFrozen,isOnline,lastActivityAt,
  /// supervisorsCount,undistributedCount,onlineSupervisors,suspendedSupervisors,decisionsLast30Days}.
  Future<Either<Failure, List<AdminJson>>> trafficManagers() =>
      OpsApi.guard(() async => asJsonList(await api.get(_tm)));

  /// مشرفين مدير حركة (عرض).
  Future<Either<Failure, List<AdminJson>>> trafficManagerSupervisors(int id) =>
      OpsApi.guard(() async => asJsonList(await api.get('$_tm/$id/supervisors')));

  /// كل قرارات مدير حركة (أو كل المديرين لو [managerId] null) بصفحات:
  /// {total, page, hasMore, groups[{key,label,count}], items[{kindAr,title,actionAr,outcome,managerName,supervisorName,note,createdAt}]}.
  Future<Either<Failure, AdminJson>> managerDecisions({int? managerId, String group = 'all', int days = 30, int page = 1}) =>
      OpsApi.guard(() async => asJson(await api.get('$_oversight/tm-decisions',
          query: {'group': group, 'managerId': managerId, 'days': days, 'page': page})));

  // ───────────────────────── المنتجات ─────────────────────────

  /// حذف نهائي لأي منتج (جديد أو مستعمل). VIP شغال: [refund] يرجّع الجزء الباقي من الباقة.
  Future<AdminActionResult> deleteProduct(int id, {required String reason, bool refund = true}) =>
      _act(() => api.post('api/Admin/products/$id/delete', {'reason': reason.trim(), 'refund': refund}));

  Future<AdminActionResult> _act(Future<OpsResult> Function() call) async {
    final result = await OpsApi.guard(call);
    return result.fold((f) => (ok: false, message: f.message), (r) => (ok: true, message: r.message));
  }
}
