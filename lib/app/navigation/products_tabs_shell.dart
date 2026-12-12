import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/app/navigation/tab_shell_bars.dart';
import 'package:barwah_app/core/auth/scope_pending_notice.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/account_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ads_review_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/complaints_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/products_chats_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/products_notifications_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/promotions_tab.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/purchases_tab.dart';

/// واجهة مشرف المنتجات الموحدة (جديد + مستعمل): بيدخل عليها على طول من غير اختيار قسم.
/// التابات: المراجعة · الترويج · طلبات الشراء · الشكاوى · الحساب.
class ProductsTabsShell extends StatefulWidget {
  const ProductsTabsShell({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<ProductsTabsShell> createState() => _ProductsTabsShellState();
}

class _ProductsTabsShellState extends State<ProductsTabsShell> with TabShellBars<ProductsTabsShell> {
  final _pageController = PageController();
  late final _stats = RemoteCubit<ProductsStats>(sl<ProductsUnifiedApi>().stats)..load();
  late final StreamSubscription<RealtimeNotification> _notices;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // منطقة العمل لسه متحددتش: بانر «تواصل مع مديرك».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScopePendingNotice.watch(context);
    });
    productsRevision.addListener(_stats.load);
    // أي إشعار جديد (إعلان، طلب، شكوى...) بيحدّث التابات والعدادات.
    _notices = RealtimeHub.instance.notifications.listen((_) => notifyProductsChanged());
  }

  @override
  void dispose() {
    productsRevision.removeListener(_stats.load);
    _notices.cancel();
    _stats.close();
    _pageController.dispose();
    ScopePendingNotice.stop();
    super.dispose();
  }

  void _selectPage(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      barsVisible = true;
    });
    animateToTab(_pageController, index);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<RemoteCubit<ProductsStats>, RemoteState<ProductsStats>>(
        bloc: _stats,
        builder: (context, _) => ValueListenableBuilder<SupervisorScope?>(
          // النطاق والصلاحيات بيوصلوا بعد أول رسم: الأزرار والعنوان بيتظبطوا.
          valueListenable: SupervisorScope.current,
          builder: (context, _, __) => _shell(context, _stats.data ?? const ProductsStats()),
        ),
      );

  Widget _shell(BuildContext context, ProductsStats stats) {
    final items = [
      FinanceNavigationItem(
        icon: Icons.pending_actions_outlined,
        label: tr(context, 'المراجعة', 'Review'),
        badgeCount: stats.reviewBadge,
      ),
      FinanceNavigationItem(
        icon: Icons.workspace_premium_outlined,
        label: tr(context, 'الترويج', 'Promotions'),
        badgeCount: stats.promotionsBadge,
      ),
      FinanceNavigationItem(
        icon: Icons.handshake_outlined,
        label: tr(context, 'طلبات الشراء', 'Purchases'),
        badgeCount: stats.purchasesBadge,
      ),
      FinanceNavigationItem(
        icon: Icons.support_agent,
        label: tr(context, 'الشكاوى', 'Complaints'),
        badgeCount: stats.complaintsBadge,
      ),
      FinanceNavigationItem(icon: Icons.person_outline, label: tr(context, 'الحساب', 'Account')),
    ];
    final pages = [
      AdsReviewTab(stats: _stats),
      const PromotionsTab(),
      const PurchasesTab(),
      const ComplaintsTab(),
      AccountTab(onLogout: widget.onLogout),
    ];
    final area = supervisorArea(context);
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: topDocked,
        badge: const UnreadEventsDot(recipient: 'product'),
        bar: FinancePageAppBar(
          title: items[_currentIndex].label,
          subtitle: [
            tr(context, 'مشرف المنتجات', 'Products supervisor'),
            if (area.isNotEmpty) area,
          ].join(' · '),
          additionalActions: [
            IconButton(
              tooltip: tr(context, 'المحادثات', 'Chats'),
              onPressed: () => pushPage<void>(context, const ProductsChatsScreen()),
              icon: const AccountChatUnreadBadge(accountId: 'product', child: MotionIcon(Icons.chat_bubble_outline)),
            ),
            IconButton(
              tooltip: tr(context, 'الإشعارات', 'Notifications'),
              onPressed: () => pushPage<void>(context, const ProductsNotificationsScreen()),
              icon: ValueListenableBuilder<int>(
                valueListenable: RealtimeHub.instance.unread,
                builder: (_, unread, child) => Badge(isLabelVisible: unread > 0, smallSize: 9, child: child),
                child: const MotionIcon(Icons.notifications_none_outlined),
              ),
            ),
          ],
        ),
      ),
      body: NotificationListener<Notification>(
        onNotification: handleBarsNotification,
        child: EdgeSwipeOpener(
          controller: _pageController,
          onOpen: () => showSidePanel<void>(context, (_) => const ProductsNotificationsScreen()),
          child: PageView(
            controller: _pageController,
            onPageChanged: (index) => setState(() {
              _currentIndex = index;
              topDocked = true;
            }),
            children: TabPageTransition.wrap(_pageController, pages),
          ),
        ),
      ),
      bottomNavigationBar: HidingBottomBar(
        visible: barsVisible,
        child: FinanceBottomNavigationBar(currentIndex: _currentIndex, onTap: _selectPage, items: items),
      ),
    );
  }
}
