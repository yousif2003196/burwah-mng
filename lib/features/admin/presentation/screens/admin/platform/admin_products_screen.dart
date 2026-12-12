import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ads_review_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaints_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/purchases_tab.dart';

/// كل منتجات التطبيق للأدمن (جديد + مستعمل) من غير نطاق: نفس تابات مشرف المنتجات الموحد
/// (المراجعة · الترويج · طلبات الشراء · الشكاوى) فوق `api/ProductsSupervisor` اللي بيرجّع
/// للأدمن كل المحافظات. تفاصيل الإعلان فيها كارت الناشر وزرار «بياناته الكاملة».
class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({super.key, this.initialTab = 0});

  /// 0 المراجعة · 1 الترويج · 2 طلبات الشراء · 3 الشكاوى.
  final int initialTab;

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  late final _stats = RemoteCubit<ProductsStats>(sl<ProductsUnifiedApi>().stats)..load();
  late final StreamSubscription<RealtimeNotification> _notices;

  @override
  void initState() {
    super.initState();
    productsRevision.addListener(_stats.load);
    _notices = RealtimeHub.instance.notifications.listen((_) => notifyProductsChanged());
  }

  @override
  void dispose() {
    productsRevision.removeListener(_stats.load);
    _notices.cancel();
    _stats.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<ProductsStats>, RemoteState<ProductsStats>>(
      bloc: _stats,
      builder: (context, _) {
        final stats = _stats.data ?? const ProductsStats();
        final tabs = [
          (tr(context, 'المراجعة', 'Review'), stats.reviewBadge),
          (tr(context, 'الترويج', 'Promotions'), stats.promotionsBadge),
          (tr(context, 'طلبات الشراء', 'Purchases'), stats.purchasesBadge),
          (tr(context, 'الشكاوى', 'Complaints'), stats.complaintsBadge),
        ];
        return DefaultTabController(
          length: tabs.length,
          initialIndex: widget.initialTab.clamp(0, tabs.length - 1),
          child: Scaffold(
            backgroundColor: AppColors.scaffold,
            appBar: AppBar(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.ink,
              elevation: 0.5,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, 'المنتجات', 'Products'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    tr(context, 'الجديد والمستعمل · كل المحافظات', 'New and used · every governorate'),
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: tr(context, 'تحديث', 'Refresh'),
                  onPressed: notifyProductsChanged,
                  icon: const Icon(Icons.refresh),
                ),
              ],
              bottom: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: AppColors.ink,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primaryDark,
                labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                tabs: [
                  for (final (label, badge) in tabs)
                    Tab(
                      child: Badge(
                        isLabelVisible: badge > 0,
                        label: Text('$badge'),
                        offset: const Offset(14, -6),
                        child: Text(label),
                      ),
                    ),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                AdsReviewTab(stats: _stats),
                const PromotionsTab(),
                const PurchasesTab(),
                const ComplaintsTab(),
              ],
            ),
          ),
        );
      },
    );
  }
}
