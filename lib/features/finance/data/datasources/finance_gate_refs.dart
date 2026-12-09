import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';

/// طلب مفتوح (أو اترفض قريب) في بوابة القرارات المالية، زي ما `GET api/FinanceGate/open-refs` بيرجّعه.
class FinanceGateRef {
  const FinanceGateRef({
    required this.id,
    required this.direction,
    required this.status,
    required this.statusLabel,
    required this.title,
    required this.method,
    required this.path,
    required this.body,
    required this.mine,
    required this.decisionNote,
    required this.createdAt,
  });

  factory FinanceGateRef.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> body = const {};
    final raw = j.str('body');
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) body = decoded.map((k, v) => MapEntry('$k'.toLowerCase(), v));
      } on FormatException {
        // مش JSON: مفيش حقول نطابق عليها.
      }
    }
    return FinanceGateRef(
      id: j.integer('id'),
      direction: j.str('direction'),
      status: j.str('status'),
      statusLabel: j.str('statusLabel'),
      title: j.str('title'),
      method: j.str('method', 'POST').toUpperCase(),
      path: FinanceGateRefs.normalize(j.str('path')),
      body: body,
      mine: j.flag('mine'),
      decisionNote: j.str('decisionNote'),
      createdAt: j.date('createdAt'),
    );
  }

  final int id;

  /// fs_to_admin / admin_to_fs.
  final String direction;

  /// pending / discussing / approved / rejected.
  final String status;
  final String statusLabel;
  final String title;
  final String method;

  /// المسار من غير query، lowercase، ومن غير `/` في الأول وبـ `/` في الآخر (`api/wallet/admin/withdrawals/5/approve/`).
  final String path;

  /// الـ body بمفاتيح lowercase (فاضي لو مش JSON أو كبير).
  final Map<String, dynamic> body;
  final bool mine;
  final String decisionNote;
  final DateTime? createdAt;

  bool get fromFinance => direction == 'fs_to_admin';
  bool get waiting => status == 'pending' || status == 'discussing';
  bool get discussing => status == 'discussing';
  bool get approved => status == 'approved';
  bool get rejected => status == 'rejected';

  /// ترتيب الأهمية لو على نفس البند كذا طلب: اتوافق (محتاج تنفيذ) ثم في نقاش ثم مستني ثم اترفض.
  int get _rank => switch (status) {
        'approved' => 0,
        'discussing' => 1,
        'pending' => 2,
        _ => 3,
      };
}

/// كاش لطلبات بوابة القرارات المالية المفتوحة، عشان كل شاشة تعلّم البند اللي عليه طلب مستني الأدمن
/// (أو اتوافق ومحتاج تنفيذ، أو اترفض). الشاشات بتنادي [refresh] مع التحميل، و[FinanceGateBadge] بيسمع [changes].
class FinanceGateRefs {
  FinanceGateRefs._();

  static List<FinanceGateRef> _items = const [];
  static DateTime? _loadedAt;
  static Future<void>? _inFlight;

  /// بيزيد كل ما الكاش يتحدث.
  static final changes = ValueNotifier<int>(0);

  static List<FinanceGateRef> get items => _items;

  /// بيحمّل من السيرفر. لو [maxAge] متحدد والكاش أحدث منه مبيحمّلش.
  /// الفشل مبيوقفش الشاشة: الكاش القديم بيفضل والشارات بس مش هتتحدث.
  static Future<void> refresh({Duration? maxAge}) {
    final at = _loadedAt;
    if (maxAge != null && at != null && DateTime.now().difference(at) < maxAge) return Future.value();
    return _inFlight ??= _load().whenComplete(() => _inFlight = null);
  }

  static Future<void> _load() async {
    // البوابة للمشرف المالي والأدمن بس؛ باقي الأدوار (زي مشرف الخدمات في شاشة الاعتراضات) مالهمش طلبات.
    if (!AuthSession.isSignedIn || !const {'Accountant', 'Admin'}.contains(AuthSession.backendRole)) {
      if (_items.isNotEmpty) {
        _items = const [];
        changes.value++;
      }
      return;
    }
    final r = await OpsApi.guard(() async => asJsonList(await sl<OpsApi>().get('api/FinanceGate/open-refs')));
    r.fold(
      (f) => debugPrint('FinanceGateRefs: could not load open-refs: ${f.message}'),
      (rows) {
        _items = [for (final row in rows) FinanceGateRef.fromJson(row)];
        _loadedAt = DateTime.now();
        changes.value++;
      },
    );
  }

  /// `"/api/Wallet/Admin/Withdrawals/5/Approve?x=1"` → `"api/wallet/admin/withdrawals/5/approve/"`.
  static String normalize(String path) {
    var p = path.trim().toLowerCase();
    final q = p.indexOf('?');
    if (q >= 0) p = p.substring(0, q);
    while (p.startsWith('/')) {
      p = p.substring(1);
    }
    return p.endsWith('/') ? p : '$p/';
  }

  static FinanceGateRef? _best(Iterable<FinanceGateRef> refs) {
    FinanceGateRef? best;
    for (final r in refs) {
      if (best == null || r._rank < best._rank) best = r;
    }
    return best;
  }

  /// الطلب على بند واحد: أي طلب مساره بيبدأ بـ [prefix] (مثلًا `'api/Wallet/Admin/Withdrawals/$id'`
  /// بيلاقي `.../Approve` و`.../Reject`). [methods] لو متحدد بيقصر على الـ methods دي.
  static FinanceGateRef? forItem(String prefix, {Set<String>? methods}) {
    final p = normalize(prefix);
    return _best(_items.where((r) => r.path.startsWith(p) && (methods == null || methods.contains(r.method))));
  }

  /// الطلب على endpoint واحد بالظبط (من غير query)، ولو [bodyKey] متحدد لازم الـ body فيه نفس القيمة
  /// (زي `POST api/FinanceControls/holds` و`userId`)، أو لو [bodyValue] null يكفي إن المفتاح موجود
  /// (زي `PUT api/FinanceControls/settings` و`cashFeePercent`).
  static FinanceGateRef? forEndpoint(String path, {String? method, String? bodyKey, Object? bodyValue}) {
    final p = normalize(path);
    final m = method?.toUpperCase();
    final key = bodyKey?.toLowerCase();
    return _best(_items.where((r) =>
        r.path == p && (m == null || r.method == m) && (key == null || (bodyValue == null ? r.body.containsKey(key) : '${r.body[key]}' == '$bodyValue'))));
  }

  /// كل الطلبات المفتوحة (مش المرفوضة) على أي endpoint من [paths]: للبانر في شاشات الإعدادات والنسب.
  static List<FinanceGateRef> openOn(Iterable<String> paths) {
    final set = {for (final p in paths) normalize(p)};
    return [
      for (final r in _items)
        if (!r.rejected && set.contains(r.path)) r,
    ]..sort((a, b) => a._rank.compareTo(b._rank));
  }
}

/// السيرفر رجّع إن الطلب اتحفظ ومستني موافقة (مش اتنفذ): `data.pendingApproval == true`.
bool isPendingApproval(OpsResult? r) {
  final d = r?.data;
  return d is Map && d['pendingApproval'] == true;
}
