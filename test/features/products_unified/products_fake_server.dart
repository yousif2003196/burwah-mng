import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:dio/dio.dart';

String _ago(int hours) => DateTime.now().toUtc().subtract(Duration(hours: hours)).toIso8601String();

const _longTitle = 'منتج تجريبي باسم طويل جداً عشان نتأكد إن الكارت مش بيطلع بره الشاشة';

Map<String, Object?> _ad(int id, {bool used = false, String status = 'pending', bool late = false}) => {
      'id': id,
      'title': id.isEven ? 'منتج تجريبي $id' : _longTitle,
      'price': 12500.0 * id,
      'isNegotiable': true,
      'condition': used ? 'used' : 'new',
      'status': status,
      'reviewNote': status == 'pending' ? null : 'الصور مش واضحة - ملاحظة تجريبية للبائع',
      'createdAt': _ago(late ? 40 : 3),
      'reviewedAt': status == 'pending' ? null : _ago(1),
      'city': 'مدينة نصر',
      'governorate': 'القاهرة',
      'categoryName': 'موبايلات وإكسسوارات',
      'sellerName': 'بائع تجريبي',
      'imageUrl': '',
      'imageCount': 4,
      'promotionPlan': id.isOdd ? 'VIP' : 'Free',
      'late': late,
    };

const _buyer = {'id': 11, 'name': 'مشتري تجريبي', 'phone': '01000000000', 'rating': 4.2, 'isVerified': true};
const _seller = {'id': 12, 'name': 'بائع تجريبي باسم طويل', 'phone': '01000000001', 'rating': 4.8, 'isVerified': true};

Map<String, Object?> _complaint(int id, String kind, {bool used = false, String state = 'new'}) => {
      'type': kind == 'auction' ? 'auction' : 'ticket',
      'id': id,
      'number': kind == 'auction' ? 'AUC-$id' : 'TCK-$id',
      'kind': kind,
      'condition': used ? 'used' : 'new',
      'state': state,
      'late': id == 5,
      'title': 'المنتج وصل مختلف عن الوصف المكتوب في الإعلان',
      'description': 'وصف تجريبي للشكوى بيتكرر على أكتر من سطر عشان نشوف شكل الكارت.',
      'createdAt': _ago(30),
      'adId': 101,
      'orderId': 33,
      'ticketId': id,
      'itemTitle': 'منتج تجريبي',
      'itemPrice': 5500,
      'itemImage': '',
      'buyer': _buyer,
      'seller': _seller,
    };

Map<String, Object?> _purchase(int id, String status) => {
      'id': id,
      'adId': 102,
      'adTitle': _longTitle,
      'adPrice': 7200,
      'imageUrl': '',
      'status': status,
      'reason': status == 'rejected' ? 'سبب تجريبي' : null,
      'createdAt': _ago(5),
      'buyerId': 11,
      'buyerName': 'مشتري تجريبي',
      'buyerPhone': '01000000000',
      'sellerId': 12,
      'sellerName': 'بائع تجريبي',
      'sellerPhone': '01000000001',
    };

Map<String, Object?> _promotion(int id, String plan, String condition, String status) => {
      'id': id,
      'advertismentId': 100 + id,
      'adTitle': _longTitle,
      'userName': 'بائع تجريبي',
      'userPhone': '01000000001',
      'plan': plan,
      'days': 5,
      'amount': 350,
      'paymentMethod': 'Wallet',
      'status': status,
      'createdAt': _ago(8),
      'condition': condition,
      'governorate': 'القاهرة',
      'vipRunningHere': 3,
      'vipLimitHere': 5,
      'vipWaitingHere': 1,
      'adPendingReview': true,
      'categoryName': 'موبايلات',
      'adPrice': 9000,
    };

/// طلب ترويج للصفحة اللي بتاخده جاهز.
final sampleAdPromotion = ProductPromotionRequest(
  id: '1',
  adReference: 'AD-101',
  productNameAr: _longTitle,
  productNameEn: _longTitle,
  merchantNameAr: 'بائع تجريبي',
  merchantNameEn: 'Seller',
  packageKey: 'premium',
  durationDays: 5,
  price: 350,
  requestedAt: DateTime.now().subtract(const Duration(hours: 4)),
  paymentConfirmedByFinance: true,
  status: ProductPromotionStatus.pending,
  adPendingReview: true,
  governorate: 'القاهرة',
  vipRunningHere: 3,
  vipWaitingHere: 1,
  vipLimitHere: 5,
  paymentNote: 'المحفظة',
  used: true,
  adPrice: 9000,
  adCategory: 'موبايلات',
);

const _split = {'all': 12, 'new': 7, 'used': 5};

/// بديل السيرفر في الاختبار: بيانات تجريبية وبيسجل اللي اتبعتله.
class FakeProductsServer extends Interceptor {
  final List<RequestOptions> gets = [];
  final List<(String, Object?)> posts = [];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.method != 'GET') {
      posts.add((options.path, options.data));
      handler.resolve(Response(
        requestOptions: options,
        statusCode: 200,
        data: <String, dynamic>{'status': 'success', 'message': 'تم'},
      ));
      return;
    }
    gets.add(options);
    final data = _data(options.path);
    if (data == null) {
      handler.reject(DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: options, statusCode: 404, data: <String, dynamic>{'message': options.path}),
      ));
      return;
    }
    handler.resolve(Response(
      requestOptions: options,
      statusCode: 200,
      data: <String, dynamic>{'status': 'success', 'data': data},
    ));
  }

  Object? _data(String path) => switch (path) {
        'api/ProductsSupervisor/stats' => <String, dynamic>{
            'pending': _split,
            'late': 3,
            'approvedToday': 18,
            'approvalRateToday': 84.0,
            'badges': {'review': 12, 'promotions': 4, 'purchases': 2, 'complaints': 5},
          },
        'api/ProductsSupervisor/ads' => <String, dynamic>{
            'items': [
              _ad(101, late: true),
              _ad(102, used: true),
              _ad(103, used: true, status: 'rejected'),
              _ad(104, status: 'approved'),
            ],
            'total': 30,
            'conditionCounts': _split,
            'statusCounts': {'pending': 12, 'edit': 3, 'approved': 40, 'rejected': 9, 'suspended': 2},
            'categories': [
              {'id': 1, 'name': 'موبايلات', 'count': 8},
            ],
          },
        'api/ProductsSupervisor/ads/101' => <String, dynamic>{
            ..._ad(101, late: true),
            'description': 'وصف تجريبي ' * 12,
            'latitude': 30.05,
            'longitude': 31.23,
            'quantity': 2,
            'categoryId': 1,
            'subCategoryId': 2,
            'subCategoryName': 'هواتف ذكية',
            'images': ['', ''],
            'specifications': [
              {'key': 'اللون', 'value': 'أسود'},
              {'key': 'السعة', 'value': '256 جيجا'},
            ],
            'seller': _seller,
            'promotion': {'plan': 'VIP', 'amount': 350, 'status': 'Pending'},
            'history': [
              {'label': 'طلب تعديل', 'note': 'الصور مش واضحة', 'by': 'مشرف تجريبي', 'at': _ago(20)},
            ],
          },
        'api/ProductsSupervisor/complaints' => <String, dynamic>{
            'items': [
              _complaint(5, 'customer'),
              _complaint(6, 'dispute', used: true),
              _complaint(7, 'auction', used: true, state: 'escalated'),
            ],
            'total': 3,
            'conditionCounts': _split,
            'stateCounts': {'needsDecision': 5, 'followUp': 2, 'waitingCustomer': 1, 'late': 1, 'escalated': 1, 'resolved': 9},
            'kindCounts': {'customer': 4, 'dispute': 3, 'auction': 1},
          },
        'api/ProductsSupervisor/complaints/ticket/5' => <String, dynamic>{
            'complaint': _complaint(5, 'customer'),
            'timeline': [
              {'label': 'متابعة', 'note': 'اتكلمت مع البائع', 'by': 'مشرف تجريبي', 'at': _ago(2)},
              {'label': 'اتفتحت الشكوى', 'at': _ago(30)},
            ],
            'hasSaleChat': true,
            'saleMessages': <Object>[],
          },
        'api/ProductsSupervisor/overview' => <String, dynamic>{
            'adsReviewed': _split,
            'promotionsDecided': _split,
            'complaintsSolved': _split,
            'approvalRate': 81.5,
            'averageReviewMinutes': 47.0,
          },
        'api/ProductsSupervisor/reports' => <String, dynamic>{
            'from': _ago(700),
            'to': _ago(0),
            'reviewed': _split,
            'approved': 9,
            'rejected': 2,
            'suspended': 1,
            'editRequested': 3,
            'approvalRate': 81.0,
            'averageReviewMinutes': 190.0,
            'promotionRevenue': 1234567.5,
            'byCategory': [
              {'name': 'موبايلات وإكسسوارات', ..._split},
              {'name': 'أجهزة منزلية', 'all': 3, 'new': 0, 'used': 3},
            ],
            'complaints': {'received': 7, 'solved': 4, 'escalated': 1, 'openNow': 3},
            'purchases': {'approved': 5, 'rejected': 1, 'frozen': 1, 'pendingNow': 2},
          },
        'api/ProductsSupervisor/audit-log' => <String, dynamic>{
            'items': [
              {'group': 'ads', 'label': 'قبول إعلان', 'condition': 'new', 'refKey': 'AD-101', 'title': _longTitle, 'at': _ago(1)},
              {
                'group': 'complaints',
                'label': 'حل نزاع بيع',
                'condition': 'used',
                'refKey': 'TCK-6',
                'title': 'منتج تجريبي',
                'note': 'اتفقوا على الاستبدال',
                'at': _ago(9),
              },
            ],
            'total': 2,
            'conditionCounts': _split,
          },
        'api/ProductsSupervisor/escalations' => [
            {
              'id': 1,
              'refKey': 'TCK-6',
              'title': 'نزاع بيع: منتج تجريبي',
              'condition': 'used',
              'reason': 'البائع مش بيرد',
              'status': 'pending',
              'atManager': true,
              'createdAt': _ago(4),
            },
          ],
        'api/WasalnyRequest/supervisor' => [_purchase(7, 'underReview'), _purchase(8, 'rejected')],
        'api/WasalnyRequest/supervisor/7' => <String, dynamic>{
            'id': 7,
            'status': 'underReview',
            'createdAt': _ago(5),
            'ad': {'id': 102, 'title': _longTitle, 'price': 7200, 'imageUrls': <String>[]},
            'buyer': _buyer,
            'seller': _seller,
            'history': [
              {'label': 'إعادة طلب شراء للمراجعة', 'by': 'مشرف تجريبي', 'at': _ago(2)},
            ],
          },
        'api/AdPromotion/All' => [
            _promotion(1, 'VIP', 'Used', 'Pending'),
            _promotion(2, 'Featured', 'New', 'Pending'),
            _promotion(3, 'VIP', 'New', 'Approved'),
          ],
        'api/AdPromotion/Settings' => <String, dynamic>{
            'maxVipAds': 5,
            'running': 3,
            'governorates': [
              {'governorateId': 1, 'governorate': 'القاهرة', 'limit': 5, 'running': 3, 'waiting': 1, 'pendingRequests': 1},
            ],
          },
        'api/AdDeletionRequests' => [
            {
              'id': 1,
              'adId': 103,
              'title': _longTitle,
              'image': '',
              'condition': 'Used',
              'ownerName': 'بائع تجريبي',
              'reason': 'بعته بره التطبيق',
              'paid': 350,
              'refund': 210,
              'daysUsed': 2,
              'createdAt': _ago(6),
            },
          ],
        'api/AdPromotionOffer/Purchase/1' => <String, dynamic>{
            'currentPrice': 350,
            'currentDays': 5,
            'countersUsed': 1,
            'countersLeft': 2,
            'offers': [
              {'id': 1, 'side': 'Supervisor', 'status': 'Countered', 'days': 7, 'price': 500, 'createdAt': _ago(5)},
              {
                'id': 2,
                'side': 'User',
                'status': 'Pending',
                'days': 7,
                'price': 400,
                'note': 'ينفع 400؟',
                'createdAt': _ago(2),
                'expiresAt': _ago(-20),
              },
            ],
          },
        'api/SupervisorWallet' => <String, dynamic>{
            'available': 12450.5,
            'held': 800,
            'minWithdrawal': 100,
            'counts': {'pending': 1},
            'requests': <Object>[],
          },
        'api/Wallet/Transactions' => [
            {'title': 'مكافأة مراجعة', 'amount': 250, 'state': 'done', 'createdAt': _ago(10)},
            {'title': 'سحب للبنك', 'amount': -800, 'state': 'pending', 'createdAt': _ago(20)},
          ],
        'api/SupervisorForAd/my-access' => <String, dynamic>{'canReviewAds': true, 'canHideAds': false},
        'api/Chat/conversations' => [
            {
              'id': 1,
              'kind': 4,
              'refId': 101,
              'otherName': 'بائع تجريبي باسم طويل جداً للاختبار',
              'lastMessage': 'تمام هعدّل الصور',
              'lastMessageAt': _ago(1),
              'unread': 2,
              'condition': 'used',
              'otherSide': 'seller',
            },
            {'id': 2, 'kind': 9, 'refId': 0, 'otherName': 'الدعم', 'lastMessage': '', 'lastMessageAt': _ago(50)},
          ],
        'api/Notification/HistoryOfNotification' => [
            {'title': 'إعلان جديد محتاج مراجعة', 'message': _longTitle, 'type': 'ad_review', 'refId': 101, 'createdAt': _ago(1)},
            {'title': 'تعميم', 'message': 'نص تجريبي', 'type': 'head_broadcast', 'createdAt': _ago(30)},
          ],
        _ => null,
      };
}
