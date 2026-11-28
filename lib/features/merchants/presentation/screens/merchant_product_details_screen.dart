import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_products_api.dart';
import 'package:barwah_app/features/merchants/data/models/merchant_product_item.dart';
import 'package:barwah_app/features/merchants/presentation/screens/ads_management_screen.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/ads_management/merchant_product_widgets.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/ads_management/product_decision_dialogs.dart';

class MerchantProductDetailsScreen extends StatefulWidget {
  const MerchantProductDetailsScreen({super.key, required this.id, this.initial});

  final int id;
  final MerchantProductItem? initial;

  @override
  State<MerchantProductDetailsScreen> createState() => _MerchantProductDetailsScreenState();
}

class _MerchantProductDetailsScreenState extends State<MerchantProductDetailsScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await MerchantProductsApi.details(widget.id);
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = merchantProductsServerMessage(error, 'تعذر تحميل المنتج'));
    }
  }

  Future<void> _decide(String decision) async {
    final d = _data;
    final name = merchantJsonString(d?['name']) ?? widget.initial?.name ?? 'المنتج';
    setState(() => _busy = true);
    final done = await runProductDecision(context, widget.id, name, decision, status: merchantJsonString(d?['reviewStatus']));
    if (!mounted) return;
    if (done) {
      _changed = true;
      await _load();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          title: const Text('تفاصيل المنتج', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
        body: d == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : MerchantProductsEmpty(icon: Icons.cloud_off_outlined, text: _error!),
              )
            : BrandRefreshIndicator(onRefresh: _load, child: _content(d)),
        bottomNavigationBar: d == null
            ? null
            : SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.cardBorder)),
                  ),
                  child: MerchantProductActions(status: merchantJsonString(d['reviewStatus']) ?? 'pending', busy: _busy, onDecide: _decide),
                ),
              ),
      ),
    );
  }

  static String _actionLabel(String action) => switch (action) {
        'approve_product' => 'قبول',
        'reject_product' => 'رفض',
        'hide_product' => 'تعليق',
        'reopen_product' => 'إعادة مراجعة',
        _ => action,
      };

  Widget _content(Map<String, dynamic> d) {
    final status = merchantJsonString(d['reviewStatus']) ?? 'pending';
    final image = merchantProductImageUrl(d['imageUrl']);
    final price = merchantJsonDouble(d['price']);
    final original = d['originalPrice'] == null ? null : merchantJsonDouble(d['originalPrice']);
    final merchant = d['merchant'] is Map ? Map<String, dynamic>.from(d['merchant'] as Map) : const <String, dynamic>{};
    final history = d['history'] is List ? (d['history'] as List).whereType<Map>().toList() : const <Map>[];
    final reason = merchantJsonString(d['reviewReason']);
    final reviewedAt = merchantJsonDate(d['reviewedAt']);

    Widget card(String title, IconData icon, List<Widget> children) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: AppColors.infoDark),
                  const SizedBox(width: 6),
                  Text(title, style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        );
    Widget row(String label, String? value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ),
              Expanded(
                child: Text(value == null || value.isEmpty ? '—' : value,
                    style: TextStyle(color: AppColors.ink, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        );
    String yes(Object? v) => v == true ? 'أيوه' : 'لأ';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        GestureDetector(
          onTap: image == null
              ? null
              : () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
                      body: Center(child: InteractiveViewer(maxScale: 5, child: Image.network(image, fit: BoxFit.contain))),
                    ),
                  )),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Container(
              decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(18)),
              clipBehavior: Clip.antiAlias,
              child: image == null
                  ? Icon(Icons.inventory_2_outlined, size: 56, color: AppColors.textMuted)
                  : Image.network(image,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) =>
                          Icon(Icons.broken_image_outlined, size: 56, color: AppColors.textMuted)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(merchantJsonString(d['name']) ?? '—',
                  style: TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
            MerchantProductStatusPill(status),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text('${merchantProductMoney(price)} ج.م', style: TextStyle(color: AppColors.ink, fontSize: 17, fontWeight: FontWeight.w800)),
            if (original != null && original > price) ...[
              const SizedBox(width: 8),
              Text('${merchantProductMoney(original)} ج.م',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13, decoration: TextDecoration.lineThrough)),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (reason != null) ...[
          MerchantProductReasonBox(status: status, reason: reason),
          const SizedBox(height: 12),
        ],
        card('بيانات المنتج', Icons.inventory_2_outlined, [
          row('الوصف', merchantJsonString(d['description'])),
          row('القسم', merchantJsonString(d['section'])),
          row('المخزون', '${merchantJsonInt(d['stock'])}'),
          if (merchantJsonDouble(d['discount']) > 0) row('الخصم', '${merchantProductMoney(merchantJsonDouble(d['discount']))}%'),
          row('عرض خاص', yes(d['isSpecialOffer'])),
          row('متاح للطلب الفوري', yes(d['isAvailableForInstantOrder'])),
          row('ظاهر للعملاء', yes(d['visible'])),
          row('رقم المنتج', 'P-${merchantJsonInt(d['id'])}'),
        ]),
        card('المراجعة', Icons.fact_check_outlined, [
          row('اتبعت للمراجعة', merchantProductAgo(merchantJsonDate(d['submittedAt']))),
          row('آخر قرار', reviewedAt == null ? null : merchantProductAgo(reviewedAt)),
          row('أخد القرار', merchantJsonString(d['reviewedBy'])),
          row('اتطلب', '${merchantJsonInt(d['ordersCount'])} طلب • ${merchantJsonInt(d['soldQuantity'])} قطعة'),
        ]),
        card('التاجر', Icons.storefront_outlined, [
          row('المتجر', merchantJsonString(merchant['storeName'])),
          row('صاحب المتجر', merchantJsonString(merchant['ownerName'])),
          row('الموبايل', merchantJsonString(merchant['phone'])),
          row('المكان', [merchantJsonString(merchant['city']), merchantJsonString(merchant['governorate'])].whereType<String>().join('، ')),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => AdsManagementScreen(merchantId: merchantJsonInt(merchant['id']), merchantName: merchantJsonString(merchant['storeName'])),
            )),
            icon: const Icon(Icons.grid_view_rounded, size: 18),
            label: const Text('كل منتجات التاجر'),
          ),
        ]),
        if (history.isNotEmpty)
          card('سجل القرارات', Icons.history_rounded, [
            for (final h in history)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Icon(Icons.circle, size: 7, color: AppColors.textMuted),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_actionLabel('${h['action']}')} — ${'${h['note'] ?? ''}'.replaceFirst(RegExp(r'^#\d+\s*'), '')}',
                        style: TextStyle(color: AppColors.ink, fontSize: 12),
                      ),
                    ),
                    Text(merchantProductAgo(merchantJsonDate(h['at'])), style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                  ],
                ),
              ),
          ]),
      ],
    );
  }
}
