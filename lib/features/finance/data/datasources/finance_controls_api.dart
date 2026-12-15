import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/ops_api.dart';

/// تحكمات المالية على السيرفر (`api/FinanceControls`): الإعدادات المالية، تعليق السحب، التسويات،
/// موافقات الأدمن، قفل اليوم، وقرارات المدير التنفيذي.
class FinanceControlsApi {
  FinanceControlsApi([OpsApi? api]) : _api = api ?? sl<OpsApi>();

  final OpsApi _api;
  static const _base = 'api/FinanceControls';

  /// الإعدادات بتتقري مرة كل دقيقة على الأكتر (حد الموافقة التانية بيظهر في كروت الصرف).
  static Map<String, dynamic>? _settings;
  static DateTime? _settingsAt;

  Future<Map<String, dynamic>> settings({bool fresh = false}) async {
    final at = _settingsAt;
    if (!fresh && _settings != null && at != null && DateTime.now().difference(at).inSeconds < 60) return _settings!;
    final d = asJson(await _api.get('$_base/settings'));
    _settings = d;
    _settingsAt = DateTime.now();
    return d;
  }

  Future<OpsResult> saveSettings(Map<String, Object?> body) async {
    final r = await _api.put('$_base/settings', body);
    _settings = null;
    return r;
  }

  Future<List<Map<String, dynamic>>> settingsLog() async => asJsonList(await _api.get('$_base/settings/log'));

  Future<List<Map<String, dynamic>>> holds({int? userId}) async =>
      asJsonList(await _api.get('$_base/holds', query: {'userId': userId}));

  Future<OpsResult> addHold({required int userId, required String reason, int? hours}) =>
      _api.post('$_base/holds', {'userId': userId, 'reason': reason, 'hours': hours});

  Future<OpsResult> liftHold(int id) => _api.post('$_base/holds/$id/lift');

  Future<OpsResult> addAdjustment({
    required int userId,
    required double amount,
    required String reason,
    String? category,
    String? reference,
  }) =>
      _api.post('$_base/adjustments', {
        'userId': userId,
        'amount': amount,
        'reason': reason,
        'category': category,
        'reference': reference,
      });

  Future<OpsResult> editExpense(int id, Map<String, Object?> body) => _api.put('$_base/expenses/$id', body);

  Future<OpsResult> voidExpense(int id, String reason) => _api.post('$_base/expenses/$id/void', {'reason': reason});

  /// status: pending / approved / rejected / withdrawn / all.
  Future<List<Map<String, dynamic>>> approvals({String status = 'pending', bool mine = false}) async =>
      asJsonList(await _api.get('$_base/approvals', query: {'status': status, 'mine': mine ? 'true' : null}));

  Future<OpsResult> approve(int id, {String? note}) => _api.post('$_base/approvals/$id/approve', {'note': note});

  Future<OpsResult> reject(int id, String note) => _api.post('$_base/approvals/$id/reject', {'note': note});

  Future<OpsResult> withdrawApproval(int id) => _api.post('$_base/approvals/$id/withdraw');

  Future<Map<String, dynamic>> dayClose({String? day}) async =>
      asJson(await _api.get('$_base/day-close', query: {'day': day}));

  Future<OpsResult> closeDay({required String day, required double bankBalance, String? note}) =>
      _api.post('$_base/day-close', {'day': day, 'bankBalance': bankBalance, 'note': note});

  /// المشرف المالي: يقدر يسجّل خروج؟ (لازم يقفل يوم النهارده الأول.)
  Future<Map<String, dynamic>> logoutCheck() async => asJson(await _api.get('$_base/logout-check'));

  Future<Map<String, dynamic>> summary() async => asJson(await _api.get('$_base/summary'));

  Future<List<Map<String, dynamic>>> myFinanceRequests({int? status}) async =>
      asJsonList(await _api.get('$_base/my-finance-requests', query: {'status': status}));

  Future<OpsResult> resubmit(int id, {double? amount, required String note}) =>
      _api.post('$_base/my-finance-requests/$id/resubmit', {'amount': amount, 'note': note});
}
