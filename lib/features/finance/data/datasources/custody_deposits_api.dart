import 'package:dio/dio.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';

/// إيداع عهدة في حساب التطبيق (`api/CustodyDeposits`): من مندوب مباشرة (ATM)، أو عهدة قديمة من مشرف مناديب.
class CustodyDeposit {
  const CustodyDeposit(this.raw);

  final Map<String, dynamic> raw;

  String _s(String k) {
    final v = raw[k];
    return v == null || '$v' == 'null' ? '' : '$v'.trim();
  }

  static double _n(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  int get id => (raw['id'] as num?)?.toInt() ?? 0;
  String get supervisorName => _s('supervisorName');
  String get supervisorPhone => _s('supervisorPhone');
  String get governorate => _s('governorate');

  /// نطاق المشرف كله (كل محافظاته)، ولو مش موجود: محافظته.
  String get place => _s('areasText').isNotEmpty ? _s('areasText') : governorate;
  double get amount => _n(raw['amount']);
  double get recordedCustody => _n(raw['recordedCustody']);
  double get merchantsAmount => _n(raw['merchantsAmount']);
  double get appAmount => _n(raw['appAmount']);
  bool get matches => raw['matches'] == true;
  String get referenceNumber => _s('referenceNumber');
  String get receiptUrl => _s('receiptUrl');
  bool get isPdf => _s('receiptKind').toLowerCase() == 'pdf' || receiptUrl.toLowerCase().endsWith('.pdf');

  /// courier = المندوب أودع بنفسه، supervisor = عهدة قديمة كانت مع مشرف مناديب.
  bool get isCourier => _s('kind') == 'courier';
  String get depositorRole => isCourier ? 'مندوب' : 'مشرف مناديب';
  String get note => _s('note');

  /// كل صور/ملفات الإيصال (المندوب ممكن يبعت أكتر من صورة).
  List<String> get receipts {
    final list = [
      for (final r in (raw['receipts'] as List? ?? const []))
        if ('$r'.trim().isNotEmpty && '$r' != 'null') '$r'.trim(),
    ];
    if (list.isEmpty && receiptUrl.isNotEmpty) list.add(receiptUrl);
    return list;
  }

  static bool isPdfUrl(String url) => url.toLowerCase().endsWith('.pdf');
  String get status => _s('status');
  String get rejectReason => _s('rejectReason');
  DateTime? get depositDate => _date('depositDate');
  DateTime? get createdAt => _date('createdAt');
  List<Map<String, dynamic>> get couriers => [
        for (final c in (raw['couriers'] as List? ?? const []))
          if (c is Map) Map<String, dynamic>.from(c),
      ];

  DateTime? _date(String k) {
    final s = _s(k);
    if (s.isEmpty) return null;
    final utc = s.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(s) ? s : '${s}Z';
    return DateTime.tryParse(utc)?.toLocal();
  }
}

class CustodyDepositsPage {
  const CustodyDepositsPage({required this.items, required this.pending, required this.pendingAmount});
  final List<CustodyDeposit> items;
  final int pending;
  final double pendingAmount;
}

class CustodyDepositsApi {
  CustodyDepositsApi({ApiConsumer? apiConsumer})
      : _api = apiConsumer ?? sl<ApiConsumer>(instanceName: 'berwah');

  final ApiConsumer _api;

  /// status: pending / confirmed / rejected / all.
  Future<CustodyDepositsPage> list({String status = 'pending'}) => _guard(() async {
        final res = await _api.get<Object>('api/CustodyDeposits', queryParameters: {'status': status});
        final body = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
        final data = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : <String, dynamic>{};
        final counts = data['counts'] is Map ? Map<String, dynamic>.from(data['counts'] as Map) : <String, dynamic>{};
        return CustodyDepositsPage(
          items: [
            for (final row in (data['items'] as List? ?? const []))
              if (row is Map) CustodyDeposit(Map<String, dynamic>.from(row)),
          ],
          pending: (counts['pending'] as num?)?.toInt() ?? 0,
          pendingAmount: CustodyDeposit._n(counts['pendingAmount']),
        );
      });

  Future<String> confirm(int id) => _guard(() async {
        final res = await _api.post<Object>('api/CustodyDeposits/$id/confirm');
        return _message(res.data, 'اتأكّد الإيداع');
      });

  Future<String> reject(int id, String reason) => _guard(() async {
        final res = await _api.post<Object>('api/CustodyDeposits/$id/reject', data: {'reason': reason});
        return _message(res.data, 'اترفض الإيداع');
      });

  static String _message(Object? body, String fallback) {
    final m = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    return m.isEmpty || m == 'null' ? fallback : m;
  }

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      final body = e.response?.data;
      final m = body is Map ? '${body['message'] ?? body['title'] ?? ''}'.trim() : '';
      throw StateError(m.isNotEmpty && m != 'null'
          ? m
          : e.response == null
              ? 'تعذر الاتصال بالسيرفر. تأكد من الإنترنت وحاول تاني.'
              : 'حصل خطأ (${e.response?.statusCode}).');
    }
  }
}
