import 'package:flutter/material.dart';

import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_data_source.dart';
import 'package:barwah_app/features/merchants/data/models/merchant_model.dart';
import 'package:barwah_app/features/merchants/data/models/supervisor_stats_model.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';

/// Real merchants (restaurants / grocery / home food) from
/// `api/supervisor/merchant`. The old entity is filled from the server response
/// so the screens stay as they are.
class MerchantsApiDataSource implements MerchantsDataSource {
  static const _egp = 'ج.م';

  @override
  Future<List<MerchantModel>> getMerchants() async {
    final rows = await MerchantsApi.merchants();
    return [for (final row in rows) _fromJson(row)];
  }

  @override
  Future<List<MerchantModel>> getSupervisedMerchants() => getMerchants();

  @override
  Future<List<MerchantModel>> searchAndFilterMerchants({
    String? query,
    MerchantStatus? statusFilter,
  }) async {
    final all = await getMerchants();
    final q = (query ?? '').trim().toLowerCase();
    return [
      for (final m in all)
        if ((statusFilter == null || m.status == statusFilter) &&
            (q.isEmpty ||
                m.name.toLowerCase().contains(q) ||
                (m.ownerName ?? '').toLowerCase().contains(q) ||
                (m.contactPhone ?? '').contains(q)))
          m,
    ];
  }

  @override
  Future<SupervisorStatsModel> getSupervisorStats() async {
    final s = await MerchantsApi.stats();
    int n(String key) => (s[key] as num?)?.toInt() ?? 0;
    final name = '${s['supervisorName'] ?? 'مشرف التجار'}';
    return SupervisorStatsModel(
      supervisorName: name,
      supervisorNameEn: name,
      supervisorTag: 'مشرف التجار',
      supervisorTagEn: 'Merchants supervisor',
      region: 'كل التجار على المنصة',
      regionEn: 'All platform merchants',
      approvedMerchantsCount: n('activeCount'),
      pendingReviewCount: n('pendingCount'),
      totalCount: n('totalMerchants'),
      activeVerifiedCount: n('activeCount'),
      underAuditCount: n('pendingCount'),
      updateRequiredCount: n('infoRequestedCount'),
      suspendedCount: n('suspendedCount') + n('rejectedCount'),
      compliancePercentage: n('compliancePercent'),
      pendingAlertsCount: n('pendingCount') + n('pendingWithdrawalsCount'),
      supervisorCode: '${s['supervisorCode'] ?? 'MRC'}',
      supervisorFullName: name,
      supervisorFullNameEn: name,
      supervisionScope: 'كل المحلات والمطاعم على المنصة',
      supervisionScopeEn: 'All stores and restaurants on the platform',
    );
  }

  // ───────────────────────── mapping ─────────────────────────

  static (String, String, IconData) _category(String type) {
    final t = type.toLowerCase();
    if (t.contains('rest') || t.contains('مطعم')) {
      return ('مطعم', 'Restaurant', Icons.restaurant_outlined);
    }
    if (t.contains('groc') || t.contains('بقال')) {
      return ('بقالة', 'Grocery', Icons.local_grocery_store_outlined);
    }
    if (t.contains('kitchen') || t.contains('home') || t.contains('بيت')) {
      return ('أكل بيتي', 'Home kitchen', Icons.soup_kitchen_outlined);
    }
    return (type.isEmpty ? 'تاجر' : type, type.isEmpty ? 'Merchant' : type, Icons.storefront_outlined);
  }

  static String _money(Object? v) {
    final d = (v as num?)?.toDouble() ?? 0;
    return d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(2);
  }

  /// أول قيمة نصية مش فاضية من المفاتيح دي (السيرفر مش ثابت في أسماء الحقول).
  static String? _firstOf(Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = '${j[k] ?? ''}'.trim();
      if (v.isNotEmpty && v != 'null') return v;
    }
    return null;
  }

  /// صورة المحل: لو المسار نسبي (/uploads/...) نكمّله بعنوان السيرفر.
  static String? _imageUrl(Map<String, dynamic> j) {
    final url = _firstOf(j, const [
      'logoUrl',
      'profileImageUrl',
      'profileImage',
      'imageUrl',
      'storeImageUrl',
      'logo',
    ]);
    return _absoluteUrl(url);
  }

  /// مسار نسبي (/uploads/...) بيتكمّل بعنوان السيرفر.
  static String? _absoluteUrl(String? url) {
    if (url == null) return null;
    if (url.startsWith('http')) return url;
    final base =
        '${RealtimeHub.instance.baseUrl}'.replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty || base == 'null') return url;
    return url.startsWith('/') ? '$base$url' : '$base/$url';
  }

  static String _date(Object? iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  /// تحويل رد السيرفر لتاجر (للقائمة ولصفحة التفاصيل).
  static MerchantModel fromServerJson(Map<String, dynamic> j) => _fromJson(j);

  static MerchantModel _fromJson(Map<String, dynamic> j) {
    final id = '${j['id']}';
    final status = '${j['status']}';
    final (catAr, catEn, icon) = _category('${j['businessType'] ?? ''}');
    final name = '${j['storeName'] ?? ''}'.trim();
    final owner = '${j['ownerName'] ?? ''}'.trim();
    final place = [
      _firstOf(j, const ['city', 'cityName']),
      _firstOf(j, const ['governorate', 'governorateName']),
    ].whereType<String>().join(' - ');
    final address = _firstOf(j, const ['address', 'area', 'location']) ?? '';
    final location = place.isNotEmpty ? place : address;

    final merchantStatus = switch (status) {
      'pending' => MerchantStatus.underAudit,
      'info' => MerchantStatus.updateRequired,
      'suspended' || 'rejected' => MerchantStatus.temporarilySuspended,
      // There's no such thing as a verified merchant: all merchants are one
      // category.
      _ => MerchantStatus.active,
    };
    final suspended = status == 'suspended' || status == 'rejected';

    final (footerAr, footerEn, footerIcon, footerColor) = switch (status) {
      'pending' => (
          'بانتظار مراجعة التسجيل',
          'Registration awaiting review',
          Icons.hourglass_top_rounded,
          AppColors.warningDark
        ),
      'info' => (
          'مطلوب استكمال بيانات',
          'More information required',
          Icons.edit_note_rounded,
          AppColors.warningDark
        ),
      'rejected' => (
          'تسجيل مرفوض',
          'Registration rejected',
          Icons.cancel_outlined,
          AppColors.dangerDark
        ),
      'suspended' => (
          'موقوف',
          'Suspended',
          Icons.pause_circle_outline_rounded,
          AppColors.dangerDark
        ),
      _ => (
          'نشط',
          'Active',
          Icons.check_circle_outline,
          AppColors.successDark
        ),
    };

    final products = <MerchantAdvertisement>[
      for (final p in (j['products'] as List<dynamic>? ?? const []))
        if (p is Map)
          MerchantAdvertisement(
            title: '${p['name'] ?? ''}',
            titleEn: '${p['name'] ?? ''}',
            reference: 'P-${p['id']}',
            price: _money(p['price']),
            imageUrl: _absoluteUrl(
              _firstOf(Map<String, dynamic>.from(p), const ['imageUrl', 'image', 'mainImageUrl']),
            ),
            status: switch ('${p['reviewStatus'] ?? ''}') {
              'pending' => MerchantAdvertisementStatus.underReview,
              'rejected' => MerchantAdvertisementStatus.rejected,
              'suspended' => MerchantAdvertisementStatus.frozen,
              _ => p['isActive'] == false
                  ? MerchantAdvertisementStatus.hidden
                  : MerchantAdvertisementStatus.approved,
            },
          ),
    ];

    final productsCount = (j['productsCount'] as num?)?.toInt() ?? 0;
    final active = (j['activeProductsCount'] as num?)?.toInt() ?? 0;
    final orders = (j['ordersCount'] as num?)?.toInt() ?? 0;
    final withdrawal = (j['pendingWithdrawalAmount'] as num?)?.toDouble() ?? 0;

    final violation = [
      '${j['violationType'] ?? ''}'.trim(),
      '${j['violationDescription'] ?? ''}'.trim(),
    ].where((e) => e.isNotEmpty).join(' - ');
    final reviewNote = '${j['reviewNote'] ?? ''}'.trim();
    final notice = suspended || status == 'info'
        ? (status == 'suspended' ? violation : reviewNote)
        : '';

    return MerchantModel(
      id: id,
      code: 'MER-$id',
      name: name.isEmpty ? owner : name,
      nameEn: name.isEmpty ? owner : name,
      category: catAr,
      categoryEn: catEn,
      categoryIcon: icon,
      crNumber: '${j['commercialRegister'] ?? ''}'.trim().isEmpty
          ? '—'
          : '${j['commercialRegister']}',
      logoUrl: _imageUrl(j),
      logoIcon: icon,
      status: merchantStatus,
      location: location,
      locationEn: location,
      adsCount: productsCount,
      adsCountLabel: '$productsCount منتج',
      adsCountLabelEn: '$productsCount products',
      adsSectionTitle: 'المنتجات',
      adsSectionTitleEn: 'Products',
      adsIcon: Icons.inventory_2_outlined,
      activityNote: 'الطلبات: $orders',
      activityNoteEn: 'Orders: $orders',
      footerStatusText: footerAr,
      footerStatusTextEn: footerEn,
      footerStatusIcon: footerIcon,
      footerStatusColor: footerColor,
      actionButtonText: 'سجل التاجر >',
      actionButtonTextEn: 'Merchant Record >',
      isSuspended: suspended,
      ownerName: owner,
      ownerNameEn: owner,
      contactPhone: '${j['phone'] ?? ''}',
      contactEmail: '${j['email'] ?? ''}',
      joinedDate: _date(j['joinedAt']),
      joinedDateEn: _date(j['joinedAt']),
      commissionPercent: (j['effectiveCommission'] as num?)?.toDouble(),
      commissionFixedAmount: (j['commissionFixedAmount'] as num?)?.toDouble(),
      commissionType: '${j['commissionType'] ?? 'default'}',
      defaultCommissionPercent: (j['defaultCommission'] as num?)?.toDouble(),
      commissionLabel: '${j['commissionLabel'] ?? ''}'.trim().isEmpty ? null : '${j['commissionLabel']}',
      activeAdsCount: active,
      // المنتجات المستنية مراجعة (مش المخفية): من العداد لو موجود، وإلا من القائمة.
      underReviewAdsCount: (j['pendingProductsCount'] as num?)?.toInt() ??
          products
              .where((p) => p.status == MerchantAdvertisementStatus.underReview)
              .length,
      pendingReviewCount: status == 'pending' ? 1 : 0,
      financialWithdrawalAlert:
          withdrawal > 0 ? 'طلب سحب معلق: ${_money(withdrawal)} $_egp' : null,
      financialWithdrawalAlertEn:
          withdrawal > 0 ? 'Pending withdrawal: ${_money(withdrawal)} EGP' : null,
      violationNotice: notice.isEmpty ? null : notice,
      violationNoticeEn: notice.isEmpty ? null : notice,
      recentAdvertisements: products.take(5).toList(),
      allAdvertisements: products,
    );
  }
}
