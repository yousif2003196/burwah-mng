import 'package:dio/dio.dart';

import 'package:barwah_app/core/network/api_consumer.dart';

class SupportInboxTicket {
  const SupportInboxTicket({
    required this.id,
    required this.ticketNumber,
    required this.category,
    required this.status,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.title,
    required this.description,
    required this.createdAt,
    this.serviceRequestNumber = '',
    this.providerName = '',
    this.price,
    this.orderNumber = '',
    this.attachments = const [],
  });

  final int id;
  final String ticketNumber;
  final String category;
  final String status;
  final String name;
  final String email;
  final String phoneNumber;
  final String title;
  final String description;
  final DateTime createdAt;
  final String serviceRequestNumber;
  final String providerName;
  final double? price;

  /// الطلب اللي التذكرة عليه ("#ORD-12")، لو فيه.
  final String orderNumber;

  /// صور المرفقات اللي العميل رفعها مع التذكرة.
  final List<String> attachments;

  bool get isClosed => status.toLowerCase() == 'closed';

  factory SupportInboxTicket.fromJson(Map<String, dynamic> json) {
    String s(String k) => (json[k] ?? '').toString();
    return SupportInboxTicket(
      id: (json['id'] as num).toInt(),
      ticketNumber: s('ticketNumber'),
      category: s('category'),
      status: s('status'),
      name: s('name'),
      email: s('email'),
      phoneNumber: s('phoneNumber'),
      title: s('title'),
      description: s('description'),
      // Server dates are UTC without a "Z".
      createdAt: DateTime.tryParse(
                  s('createdAt').isEmpty || s('createdAt').endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(s('createdAt'))
                      ? s('createdAt')
                      : '${s('createdAt')}Z')
              ?.toLocal() ??
          DateTime.now(),
      serviceRequestNumber: s('serviceRequestNumber'),
      providerName: s('providerName'),
      price: (json['price'] as num?)?.toDouble(),
      orderNumber: s('orderNumber'),
      attachments: [
        if (json['attachments'] is List)
          for (final url in json['attachments'] as List)
            if ('$url'.trim().isNotEmpty) '$url'.trim(),
      ],
    );
  }
}

/// GET api/Supporter/Inbox, POST api/Supporter/Inbox/{id}/Close and /Reply.
class SupportInboxApiDataSource {
  SupportInboxApiDataSource({required this.apiConsumer});

  final ApiConsumer apiConsumer;

  Future<List<SupportInboxTicket>> load({String? status}) async {
    final response = await apiConsumer.get<Object>(
      'api/Supporter/Inbox',
      queryParameters: {
        if (status != null) 'status': status,
        'page': 1,
        'pageSize': 100,
      },
    );
    final body = response.data;
    var data = body is Map<String, dynamic> ? body['data'] : body;
    if (data is Map<String, dynamic>) {
      data = data['items'] ?? data['data'];
    }
    if (data is! List) {
      throw const FormatException('Inbox: data must be a list.');
    }
    // تذاكر المناديب (TicketCategory.Couriers = 6) بتروح لمشرف المناديب بس،
    // فمتتكررش هنا حتى لو السيرفر رجّعها.
    return [
      for (final item in data)
        if (item is Map<String, dynamic> && !_isCouriers(item['category']))
          SupportInboxTicket.fromJson(item),
    ];
  }

  static bool _isCouriers(Object? category) {
    final c = '${category ?? ''}'.trim().toLowerCase();
    return c == 'couriers' || c == '6';
  }

  /// الباك إند مستني body من نوع CloseTicketDto {resolution}، فبنبعته دايمًا حتى لو فاضي.
  Future<void> close(int id, {String? resolution}) async {
    await apiConsumer.post<Object>(
      'api/Supporter/Inbox/$id/Close',
      data: {'resolution': resolution},
    );
  }
  /// رد المشرف على العميل؛ بيوصله كإشعار support_ticket_reply.
  /// بيرجع رسالة السيرفر، ولو فشل بيرمي StateError برسالة السيرفر.
  Future<String> reply(int id, String message) async {
    try {
      final response = await apiConsumer.post<Object>(
        'api/Supporter/Inbox/$id/Reply',
        data: {'message': message},
      );
      final body = response.data;
      final text = body is Map ? '${body['message'] ?? ''}'.trim() : '';
      return text.isEmpty || text == 'null' ? 'تم إرسال الرد للعميل' : text;
    } on DioException catch (error) {
      final body = error.response?.data;
      final text = body is Map ? '${body['message'] ?? body['title'] ?? ''}'.trim() : '';
      throw StateError(text.isNotEmpty && text != 'null'
          ? text
          : error.response == null
              ? 'تعذر الاتصال بالسيرفر. تأكد من الإنترنت وحاول تاني.'
              : 'تعذر إرسال الرد (${error.response?.statusCode}).');
    }
  }
}
