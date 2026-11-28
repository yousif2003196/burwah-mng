import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_products_api.dart';
import 'package:barwah_app/features/merchants/data/models/merchant_product_item.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_product_details_screen.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/ads_management/merchant_product_widgets.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/ads_management/product_decision_dialogs.dart';

// Real merchant products from the server: a new or edited product stays hidden
// from customers until the merchants supervisor approves it. Decisions:
// approve, reject with a reason, suspend with a reason, and revisit the
// decision.

/// The merchants supervisor's "products" tab (or one merchant's products when
/// [merchantId] is set).
class AdsManagementScreen extends StatefulWidget {
  const AdsManagementScreen({super.key, this.merchantId, this.merchantName});

  final int? merchantId;
  final String? merchantName;

  @override
  State<AdsManagementScreen> createState() => _AdsManagementScreenState();
}

class _AdsManagementScreenState extends State<AdsManagementScreen> {
  static const _pageSize = 30;
  static const _tabs = [
    ('pending', 'قيد المراجعة'),
    ('approved', 'ظاهرة'),
    ('suspended', 'معلّقة'),
    ('rejected', 'مرفوضة'),
  ];

  late String _status = widget.merchantId != null ? 'all' : 'pending';
  final _search = TextEditingController();
  List<MerchantProductItem> _items = [];
  int _total = 0;
  int _page = 0;
  ProductCounts _counts = (pending: 0, approved: 0, rejected: 0, suspended: 0);
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  final Set<int> _busy = {};

  bool get _single => widget.merchantId != null;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// [silent] = pull-to-refresh: the pull logo is enough, with no second
  /// spinner inside the list.
  Future<void> _reload({bool silent = false}) async {
    setState(() {
      _loading = !silent;
      _error = null;
    });
    try {
      final r = await MerchantProductsApi.list(
        status: _status,
        search: _search.text,
        merchantId: widget.merchantId,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        _counts = r.counts;
        _page = 1;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = merchantProductsServerMessage(error, 'تعذر تحميل المنتجات. اسحب للتحديث.');
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _items.length >= _total) return;
    setState(() => _loadingMore = true);
    try {
      final r = await MerchantProductsApi.list(
        status: _status,
        search: _search.text,
        merchantId: widget.merchantId,
        page: _page + 1,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...r.items];
        _page++;
        _total = r.total;
        _loadingMore = false;
      });
    } on Object {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _select(String status) {
    if (status == _status) return;
    setState(() {
      _status = status;
      _items = [];
    });
    _reload();
  }

  Future<void> _decide(MerchantProductItem item, String decision) async {
    setState(() => _busy.add(item.id));
    final done = await runProductDecision(context, item.id, item.name, decision, status: item.status);
    if (!mounted) return;
    setState(() => _busy.remove(item.id));
    if (done) await _reload();
  }

  Future<void> _open(MerchantProductItem item) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MerchantProductDetailsScreen(id: item.id, initial: item)),
    );
    if (changed == true && mounted) await _reload();
  }

  int _countOf(String status) => switch (status) {
        'pending' => _counts.pending,
        'approved' => _counts.approved,
        'suspended' => _counts.suspended,
        'rejected' => _counts.rejected,
        _ => _counts.pending + _counts.approved + _counts.suspended + _counts.rejected,
      };

  @override
  Widget build(BuildContext context) {
    final tabs = [if (_single) ('all', 'الكل'), ..._tabs];
    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _reload(),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              hintText: _single ? 'ابحث باسم المنتج' : 'ابحث باسم المنتج أو المتجر',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _search.clear();
                        _reload();
                      },
                    ),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.cardBorder)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.cardBorder)),
            ),
          ),
        ),
        SizedBox(
          height: 50,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            children: [
              for (final t in tabs) ...[
                MerchantProductsFilterChip(
                  label: t.$2,
                  count: _countOf(t.$1),
                  selected: _status == t.$1,
                  alert: t.$1 == 'pending',
                  onTap: () => _select(t.$1),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        Expanded(
          child: BrandRefreshIndicator(
            onRefresh: () => _reload(silent: true),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _loadMore();
                return false;
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 8, 16, _single ? 24 : 120),
                children: [
                  if (_status == 'pending' && _items.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'المنتجات دي مش ظاهرة للعملاء لحد ما تقبلها. الأقدم الأول.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ),
                  if (_loading && _items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null && _items.isEmpty)
                    MerchantProductsEmpty(icon: Icons.cloud_off_outlined, text: _error!)
                  else if (_items.isEmpty)
                    MerchantProductsEmpty(
                      icon: _status == 'pending' ? Icons.task_alt_rounded : Icons.inventory_2_outlined,
                      text: _status == 'pending' ? 'مفيش منتجات مستنية مراجعة دلوقتي' : 'مفيش منتجات هنا',
                    )
                  else ...[
                    for (final item in _items) ...[
                      ScrollFx(
                        child: MerchantProductCard(
                          item: item,
                          showMerchant: !_single,
                          busy: _busy.contains(item.id),
                          onOpen: () => _open(item),
                          onDecide: (d) => _decide(item, d),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_items.length < _total)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: _single
          ? AppBar(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.ink,
              title: Text('منتجات ${widget.merchantName ?? 'التاجر'}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            )
          : null,
      body: body,
    );
  }
}
