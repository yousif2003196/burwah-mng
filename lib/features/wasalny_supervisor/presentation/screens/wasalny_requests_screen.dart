import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/wasalny_supervisor/data/models/wasalny_request_model.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_request_details_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_requests/wasalny_request_widgets.dart';

String _timeAgo(DateTime at, bool ar) {
  final span = DateTime.now().difference(at);
  if (span.inMinutes < 1) return ar ? 'الآن' : 'Just now';
  if (span.inMinutes < 60) {
    return ar ? 'منذ ${span.inMinutes} دقيقة' : '${span.inMinutes} min ago';
  }
  if (span.inHours < 24) {
    return ar ? 'منذ ${span.inHours} ساعة' : '${span.inHours} h ago';
  }
  return ar ? 'منذ ${span.inDays} يوم' : '${span.inDays} d ago';
}

/// Wasalny requests: every new buyer request for a used product lands here
/// first.
/// The supervisor reviews both parties, then approves (opens a chat between
/// seller and buyer), rejects (reason sent to the buyer) or freezes (reason
/// sent to the seller). Any decided request moves to the archive, and the
/// supervisor can send it back to review.
class WasalnyRequestsScreen extends StatefulWidget {
  const WasalnyRequestsScreen({super.key});

  @override
  State<WasalnyRequestsScreen> createState() => _WasalnyRequestsScreenState();
}

class _WasalnyRequestsScreenState extends State<WasalnyRequestsScreen> {
  ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  bool _archive = false;
  List<WasalnyRequestModel> _items = const [];
  int _reviewCount = 0;
  int _archiveCount = 0;
  bool _loading = true;
  bool _failed = false;
  Timer? _timer;
  StreamSubscription<dynamic>? _live;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => _load(quiet: true));
    _live = RealtimeHub.instance.notifications
        .where((n) => n.type == 'wasalny_request_new')
        .listen((_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _live?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!AuthSession.isSignedIn) {
      setState(() => _loading = false);
      return;
    }
    if (!quiet) setState(() => _loading = true);
    try {
      // Loads every request page by page (not just the first 100).
      const pageSize = 200;
      final items = <WasalnyRequestModel>[];
      Object? counts;
      for (var page = 1; page <= 10; page++) {
        final response = await _api.get<Object>(
          ApiEndpoints.wasalnyRequests,
          queryParameters: {'tab': _archive ? 'archive' : 'review', 'page': page, 'pageSize': pageSize},
        );
        final body = response.data;
        if (body is! Map || body['data'] is! List) throw const FormatException('bad requests');
        counts ??= body['counts'];
        final rows = body['data'] as List;
        for (final item in rows) {
          if (item is Map<String, dynamic>) items.add(WasalnyRequestModel(item));
        }
        if (rows.length < pageSize) break;
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        if (counts is Map) {
          _reviewCount = (counts['review'] as num?)?.toInt() ?? _reviewCount;
          _archiveCount = (counts['archive'] as num?)?.toInt() ?? _archiveCount;
        }
        _loading = false;
        _failed = false;
      });
    } on Object catch (error) {
      debugPrint('Wasalny requests load failed: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _items.isEmpty;
      });
    }
  }

  void _setTab(bool archive) {
    if (_archive == archive) return;
    setState(() {
      _archive = archive;
      _items = const [];
    });
    _load();
  }

  Future<void> _open(WasalnyRequestModel request) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => WasalnyRequestDetailsScreen(requestId: request.id),
      ),
    );
    if (changed == true) _load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final ar = isArabicLocale(context);
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _TabChip(
                    label: '${ar ? 'قيد المراجعة' : 'Under review'} ($_reviewCount)',
                    selected: !_archive,
                    onTap: () => _setTab(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TabChip(
                    label: '${ar ? 'الأرشيف' : 'Archive'} ($_archiveCount)',
                    selected: _archive,
                    onTap: () => _setTab(true),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _body(ar)),
        ],
      ),
    );
  }

  Widget _body(bool ar) {
    if (!AuthSession.isSignedIn) {
      return _Message(text: ar ? 'سجّل الدخول لعرض الطلبات' : 'Sign in to see the requests');
    }
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return Center(
        child: TextButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: Text(ar ? 'تعذر تحميل الطلبات — إعادة المحاولة' : 'Could not load — retry'),
        ),
      );
    }
    return BrandRefreshIndicator(
      onRefresh: () => _load(quiet: true),
      child: _items.isEmpty
          ? ListView(
              children: [
                SizedBox(
                  height: 280,
                  child: _Message(
                    text: _archive
                        ? (ar ? 'الأرشيف فاضي' : 'The archive is empty')
                        : (ar ? 'مفيش طلبات قيد المراجعة' : 'No requests under review'),
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
              itemCount: _items.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _RequestCard(request: _items[i], onTap: () => _open(_items[i])),
            ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
    ),
  );
}

class _TabChip extends StatelessWidget {
  const _TabChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? AppColors.primaryDark : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selected ? AppColors.primaryDark : AppColors.cardBorder),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 13,
          color: selected ? Colors.white : AppColors.textPrimary,
        ),
      ),
    ),
  );
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onTap});

  final WasalnyRequestModel request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ar = isArabicLocale(context);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('#REQ-${request.id}', style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  WasalnyRequestStatusChip(status: request.status),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: request.imageUrl.isEmpty
                          ? ColoredBox(color: AppColors.surfaceMuted, child: Icon(Icons.image_outlined, color: AppColors.textMuted))
                          : Image.network(
                              request.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stack) => ColoredBox(color: AppColors.surfaceMuted, child: Icon(Icons.broken_image_outlined, color: AppColors.textMuted)),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(request.adTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('${request.adPrice.toStringAsFixed(request.adPrice % 1 == 0 ? 0 : 2)} ${ar ? 'ج.م' : 'EGP'}', style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _PersonLine(icon: Icons.shopping_bag_outlined, label: ar ? 'المشتري' : 'Buyer', name: request.buyerName, phone: request.buyerPhone),
              const SizedBox(height: 4),
              _PersonLine(icon: Icons.storefront_outlined, label: ar ? 'البائع' : 'Seller', name: request.sellerName, phone: request.sellerPhone),
              if (request.reason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '${ar ? 'السبب' : 'Reason'}: ${request.reason}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.dangerDark, fontSize: 12),
                ),
              ],
              const SizedBox(height: 8),
              Text(_timeAgo(request.createdAt, ar), style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonLine extends StatelessWidget {
  const _PersonLine({required this.icon, required this.label, required this.name, required this.phone});

  final IconData icon;
  final String label;
  final String name;
  final String phone;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: AppColors.textSecondary),
      const SizedBox(width: 6),
      Text('$label: ', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      Expanded(
        child: Text(
          phone.isEmpty ? name : '$name • $phone',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

// ───────────────────────── details ─────────────────────────
