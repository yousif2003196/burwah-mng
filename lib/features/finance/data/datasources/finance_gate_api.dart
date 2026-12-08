import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';

/// موافقات القرارات المالية (`api/FinanceGate`).
///
/// أي عملية مالية من المشرف المالي بتتحفظ وتستنى الأدمن العام، وأي تعديل يطلبه الأدمن بيستنى المشرف المالي.
/// بعد الموافقة المشرف المالي بيبعت نفس الطلب تاني مع هيدر `X-Finance-Approval` ([execute]) فيتنفذ.
class FinanceGateApi {
  FinanceGateApi([OpsApi? api]) : _api = api ?? sl<OpsApi>();

  final OpsApi _api;
  static const _base = 'api/FinanceGate';

  /// [box]: admin_inbox / admin_sent / fs_mine / fs_from_admin. [status]: open / done / all.
  Future<Map<String, dynamic>> list({required String box, String status = 'open', String? category}) async =>
      asJson(await _api.get(_base, query: {'box': box, 'status': status, 'category': category}));

  Future<Map<String, dynamic>> counts() async => asJson(await _api.get('$_base/counts'));

  Future<Map<String, dynamic>> details(int id) async => asJson(await _api.get('$_base/$id'));

  Future<OpsResult> approve(int id, {String? note}) => _api.post('$_base/$id/approve', {'note': note});

  Future<OpsResult> approveMany(List<int> ids, {String? note}) => _api.post('$_base/approve-many', {'ids': ids, 'note': note});

  Future<OpsResult> reject(int id, String note) => _api.post('$_base/$id/reject', {'note': note});

  Future<OpsResult> cancel(int id) => _api.post('$_base/$id/cancel');

  Future<OpsResult> message(int id, String text) => _api.post('$_base/$id/messages', {'text': text});

  /// الحقول اللي بتتكتب وقت التنفيذ (زي رقم التحويل) لو الطلب محتاجها.
  static bool needsTransferRef(Map<String, dynamic> exec) {
    final path = exec.str('path').toLowerCase();
    return path.contains('/withdrawals/') && path.endsWith('/approve');
  }

  static String transferRefOf(Map<String, dynamic> exec) {
    try {
      final body = jsonDecode(exec.str('body'));
      if (body is Map) {
        for (final e in body.entries) {
          if ('${e.key}'.toLowerCase() == 'transferref') return '${e.value ?? ''}';
        }
      }
    } on Object {
      // مش JSON.
    }
    return '';
  }

  /// بينفّذ الطلب اللي اتوافق عليه: نفس الـ method والمسار والـ body، مع [overrides] للحقول اللي بتتكتب وقت التنفيذ.
  Future<OpsResult> execute(int id, {Map<String, Object?> overrides = const {}}) async {
    final d = await details(id);
    final exec = d.obj('exec');
    var path = exec.str('path');
    if (path.startsWith('/')) path = path.substring(1);
    Object? body = exec['body'] is String && exec.str('body').isNotEmpty ? exec.str('body') : null;
    if (overrides.isNotEmpty) {
      Map<String, dynamic> map = {};
      if (body is String) {
        final decoded = jsonDecode(body);
        if (decoded is Map) map = decoded.map((k, v) => MapEntry('$k', v));
      }
      for (final e in overrides.entries) {
        final existing = map.keys.where((k) => k.toLowerCase() == e.key.toLowerCase()).toList();
        for (final k in existing) {
          map.remove(k);
        }
        map[e.key] = e.value;
      }
      body = jsonEncode(map);
    }
    final response = await _api.apiConsumer.dio.request<Object?>(
      path,
      data: body,
      options: Options(
        method: exec.str('method', 'POST'),
        contentType: Headers.jsonContentType,
        headers: {exec.str('header', 'X-Finance-Approval'): '$id'},
      ),
    );
    return OpsResult.from(response.data);
  }
}
