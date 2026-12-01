import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_review_cubit.dart';
import 'package:barwah_app/features/products/presentation/screens/product_ads_review_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_promotions_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_complaints_hub_screen.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/messaging/presentation/screens/local_event_inbox_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_profile_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
class ProductSupervisorTabsShell extends StatefulWidget {
  final VoidCallback onLogout;

  /// للأدمن فقط: العودة لشاشة اختيار القسم.
  final VoidCallback? onSwitchSection;

  const ProductSupervisorTabsShell({
    super.key,
    required this.onLogout,
    this.onSwitchSection,
  });

  @override
  State<ProductSupervisorTabsShell> createState() =>
      _ProductSupervisorTabsShellState();
}

class _ProductSupervisorTabsShellState
    extends State<ProductSupervisorTabsShell> {
  late final PageController _pageController = PageController(initialPage: 3);
  int _currentIndex = 3;
  bool _isBarsVisible = true;
  // الشريط العلوي له حالة مستقلة: لا يرجع بالسحب لأعلى، فقط عند أول الصفحة.
  bool _topDocked = true;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    LocalEventStore.revision.addListener(_loadUnreadNotifications);
    // الحساب الحقيقي: عدّاد إشعارات السيرفر (نفس اللي في قسم التجار).
    RealtimeHub.instance.unread.addListener(_loadUnreadNotifications);
    _loadUnreadNotifications();
    // عدّاد تبويب الشكاوى (شكاوى مفتوحة + تصعيدات رجعت + بلاغات مزادات بانتظار القرار).
    ProductComplaintsCounts.current.addListener(_onCounts);
    ProductComplaintsCounts.refresh();
  }

  void _onCounts() {
    if (mounted) setState(() {});
  }

  Future<void> _loadUnreadNotifications() async {
    if (AuthSession.isSignedIn) {
      final unread = RealtimeHub.instance.unread.value;
      if (mounted && unread != _unreadNotifications) {
        setState(() => _unreadNotifications = unread);
      }
      return;
    }
    try {
      final events = await LocalEventStore().getEvents('products');
      if (mounted) {
        setState(() => _unreadNotifications =
            events.where((event) => !event.isRead).length);
      }
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'product supervisor notification badge',
      ));
    }
  }

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_loadUnreadNotifications);
    RealtimeHub.instance.unread.removeListener(_loadUnreadNotifications);
    ProductComplaintsCounts.current.removeListener(_onCounts);
    _pageController.dispose();
    super.dispose();
  }

  void _selectPage(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _isBarsVisible = true;
    });
    // عند القفز لتبويب بعيد ننتقل أولاً لجاره مباشرة، ثم نحرّك خطوة واحدة،
    // فلا تُبنى التبويبات الوسيطة ولا يظهر تقطيع.
    if (_pageController.positions.length == 1) {
      final from = (_pageController.page ?? _pageController.initialPage.toDouble()).round();
      if ((index - from).abs() > 1) {
        _pageController.jumpToPage(index > from ? index - 1 : index + 1);
      }
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
  }

  /// الحساب الحقيقي: الشاشة المشتركة لإشعارات السيرفر؛ المحلية للوضع التجريبي بس.
  Widget _noticesScreen(AppLocalizations l10n) => AuthSession.isSignedIn
      ? ServerNotificationsScreen(title: l10n.productNotificationsTitle)
      : LocalEventInboxScreen(
          recipient: 'products',
          title: l10n.productNotificationsTitle,
        );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final navItems = [
      FinanceNavigationItem(
        icon: Icons.person_outline,
        label: l10n.productAccountTab,
      ),
      // التقارير اتنقلت للبروفايل، والشكاوى خدت مكانها.
      FinanceNavigationItem(
        icon: Icons.report_gmailerrorred_outlined,
        label: 'الشكاوى',
        badgeCount: ProductComplaintsCounts.current.value.total,
      ),
      FinanceNavigationItem(
        icon: Icons.workspace_premium_outlined,
        label: l10n.productSubscriptionsTab,
      ),
      FinanceNavigationItem(
        icon: Icons.pending_actions_outlined,
        label: l10n.productReviewTab,
      ),
    ];
    final titles = [
      l10n.productAccountTab,
      'الشكاوى',
      l10n.productSubscriptionsTab,
      l10n.productReviewTab,
    ];
    final pages = [
      ProductSupervisorProfileScreen(onLogout: widget.onLogout),
      const ProductComplaintsHubScreen(),
      const ProductPromotionsScreen(),
      BlocProvider(
        create: (_) => sl<ProductReviewCubit>()..loadReviews(),
        child: const ProductAdsReviewScreen(),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: _topDocked,
        badge: const UnreadEventsDot(recipient: 'products'),
        bar: FinancePageAppBar(
                title: titles[_currentIndex],
                subtitle: l10n.productSupervisorRoleBadge,
                showProfileButton: true,
                onProfilePressed: () => _selectPage(0),
                additionalActions: [
                    if (widget.onSwitchSection != null)
                      SwitchSectionButton(onPressed: widget.onSwitchSection!),
                    if (_currentIndex == 3) ...[
                        IconButton(
                          tooltip: l10n.productChatsTitle,
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const AccountConversationsScreen(accountId: 'products'),
                            ),
                          ),
                          icon: const AccountChatUnreadBadge(accountId: 'products', child: MotionIcon(Icons.chat_bubble_outline)),
                        ),
                        IconButton(
                          tooltip: l10n.productNotificationsTitle,
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => _noticesScreen(l10n),
                            ),
                          ),
                          icon: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const MotionIcon(Icons.notifications_none_outlined),
                              if (_unreadNotifications > 0)
                                PositionedDirectional(
                                  top: -6,
                                  end: -7,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 17,
                                      minHeight: 17,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.danger,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: CountText(
                                      _unreadNotifications > 99
                                          ? '99+'
                                          : '$_unreadNotifications',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                  ],
              ),
      ),
      body: NotificationListener<Notification>(
        onNotification: (event) {
          // لو المحتوى لم يعد قابلاً للتمرير (مثلاً بعد اختفاء الشريطين واتساع
          // الشاشة) لا يوجد سكرول يعيد الشريطين، فنعيدهما هنا.
          if (event is ScrollMetricsNotification) {
            if (event.metrics.axis == Axis.vertical &&
                event.metrics.maxScrollExtent <= 4 &&
                (!_topDocked || !_isBarsVisible)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                setState(() {
                  _topDocked = true;
                  _isBarsVisible = true;
                });
              });
            }
            return false;
          }
          if (event is! ScrollNotification) return false;
          final notification = event;
          if (notification.metrics.axis == Axis.vertical) {
            final direction = notification is UserScrollNotification
                ? notification.direction
                : null;
            final atTop = notification.metrics.pixels <= 4;
            // الشريط العلوي لما يتلف بيكبّر مساحة المحتوى بارتفاعه. لو المحتوى
            // أقصر من كده، لفّه بيلغي السكرول فيرجع الشريط تاني ويتكرر (رعشة
            // الهيدر واختفاء/ظهور الشريط مع السحب للتحديث). فمنخبيش إلا لو فيه مساحة.
            final roomy = notification.metrics.maxScrollExtent >
                (_topDocked
                    ? MediaQuery.paddingOf(context).top + kToolbarHeight + 32
                    : 4);
            var bars = _isBarsVisible;
            var top = _topDocked;
            if (direction == ScrollDirection.reverse && roomy) {
              bars = false;
            } else if (direction == ScrollDirection.forward) {
              bars = true;
            }
            if (atTop && notification is ScrollEndNotification) {
              top = true;
            } else if (roomy &&
                notification is ScrollUpdateNotification &&
                (notification.scrollDelta ?? 0) > 0 &&
                notification.metrics.pixels > 24) {
              top = false;
            }
            if (bars != _isBarsVisible || top != _topDocked) {
              setState(() {
                _isBarsVisible = bars;
                _topDocked = top;
              });
            }
          }
          return false;
        },
        child: EdgeSwipeOpener(
          controller: _pageController,
          onOpen: () => showSidePanel<void>(
            context,
            (_) => _noticesScreen(l10n),
          ),
          child: PageView(
          controller: _pageController,
          pageSnapping: true,
          allowImplicitScrolling: true,
          onPageChanged: (index) => setState(() {
              _currentIndex = index;
              _topDocked = true;
            }),
          children: TabPageTransition.wrap(_pageController, pages),
        ),
        ),
      ),
      bottomNavigationBar: HidingBottomBar(
        // بيستخبى بالتزحلق لتحت (ارتفاعه ثابت)، فالصفحة مش بتتقاس من الأول وإنت بتسحب.
        visible: _isBarsVisible,
        child: FinanceBottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: _selectPage,
              items: navItems,
            ),
      ),
    );
  }
}
