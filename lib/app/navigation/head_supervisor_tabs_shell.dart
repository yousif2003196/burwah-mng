import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_complaints_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_more_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_overview_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_profile_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_requests_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_supervisors_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/local_event_inbox_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class HeadSupervisorTabsShell extends StatefulWidget {
  final VoidCallback onLogout;

  const HeadSupervisorTabsShell({super.key, required this.onLogout});

  @override
  State<HeadSupervisorTabsShell> createState() => _HeadSupervisorTabsShellState();
}

class _HeadSupervisorTabsShellState extends State<HeadSupervisorTabsShell> {
  final _events = LocalEventStore();
  late final PageController _pageController = PageController();
  static const List<Widget> _pages = [
    HeadSupervisorOverviewScreen(),
    HeadSupervisorSupervisorsScreen(),
    HeadSupervisorRequestsScreen(),
    HeadSupervisorComplaintsScreen(),
    // أدوات الإدارة والإشعارات العامة (اتنقلت من البروفايل).
    HeadSupervisorMoreScreen(),
  ];
  int _currentIndex = 0;
  bool _barsVisible = true;
  int _unreadNotifications = 0;
  // الشريط العلوي له حالة مستقلة: لا يرجع بالسحب لأعلى، فقط عند أول الصفحة.
  bool _topDocked = true;

  void _selectPage(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _barsVisible = true;
    });
    // عند القفز لتبويب بعيد ننتقل أولاً لجاره مباشرة، ثم نحرّك خطوة واحدة،
    // فلا تُبنى التبويبات الوسيطة ولا يظهر تقطيع.
    if (_pageController.positions.length == 1) {
      final from = (_pageController.page ?? _pageController.initialPage.toDouble()).round();
      if ((index - from).abs() > 1) {
        _pageController.jumpToPage(index > from ? index - 1 : index + 1);
      }
    }
    _pageController.animateToPage(index, duration: const Duration(milliseconds: 320), curve: Curves.easeInOutCubic);
  }

  Future<void> _showProfile() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HeadSupervisorProfileScreen(onLogout: widget.onLogout),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    LocalEventStore.revision.addListener(_loadUnreadNotifications);
    // الحساب الحقيقي: عدّاد إشعارات السيرفر (نفس باقي الأقسام).
    RealtimeHub.instance.unread.addListener(_loadUnreadNotifications);
    _loadUnreadNotifications();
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
      final events = await _events.getEvents('head');
      if (mounted) {
        setState(() => _unreadNotifications =
            events.where((event) => !event.isRead).length);
      }
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor notification badge',
      ));
    }
  }

  /// الحساب الحقيقي: إشعارات السيرفر (استدعاءات، تصعيدات، رد المالية...)؛
  /// المحلية للوضع التجريبي بس.
  Widget _noticesScreen(AppLocalizations l10n) => AuthSession.isSignedIn
      ? ServerNotificationsScreen(title: l10n.productNotificationsTitle)
      : LocalEventInboxScreen(
          recipient: 'head',
          title: l10n.productNotificationsTitle,
        );

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_loadUnreadNotifications);
    RealtimeHub.instance.unread.removeListener(_loadUnreadNotifications);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final titles = [
      headSupervisorText(context, arabic: 'نظرة عامة', english: 'Overview'),
      headSupervisorText(context, arabic: 'المشرفون', english: 'Supervisors'),
      headSupervisorText(context, arabic: 'كل الطلبات', english: 'All requests'),
      headSupervisorText(context, arabic: 'الشكاوى', english: 'Complaints'),
      headSupervisorText(context, arabic: 'المزيد', english: 'More'),
    ];
    final navItems = [
      FinanceNavigationItem(icon: Icons.dashboard_outlined, label: titles[0]),
      FinanceNavigationItem(icon: Icons.people_outline, label: titles[1]),
      FinanceNavigationItem(icon: Icons.assignment_outlined, label: titles[2]),
      FinanceNavigationItem(icon: Icons.shield_outlined, label: titles[3]),
      FinanceNavigationItem(icon: Icons.more_horiz, label: titles[4]),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        // ثابت دايمًا عند رئيس المشرفين: لفّ الشريط كان بيخفيه ويغيّر ارتفاع
        // المحتوى فجأة أثناء السكرول (قفزة)، ومكانش بيرجع غير عند أول الصفحة.
        docked: true,
        badge: const UnreadEventsDot(recipient: 'head'),
        bar: FinancePageAppBar(
                title: _currentIndex == 0
                    ? headSupervisorText(context,
                        arabic: 'الرئيسية', english: 'Home')
                    : titles[_currentIndex],
                subtitle: null,
                showProfileButton: true,
                showLanguageToggle: false,
                onProfilePressed: _showProfile,
                additionalActions: [
                  IconButton(
                    tooltip: l10n.productChatsTitle,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccountConversationsScreen(
                          accountId: 'head',
                        ),
                      ),
                    ),
                    icon: const AccountChatUnreadBadge(
                      accountId: 'head',
                      child: MotionIcon(Icons.chat_bubble_outline),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.productNotificationsTitle,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _noticesScreen(l10n),
                      ),
                    ),
                    icon: Stack(clipBehavior: Clip.none, children: [
                      const MotionIcon(Icons.notifications_none_outlined),
                      if (_unreadNotifications > 0)
                        PositionedDirectional(
                          top: -6,
                          end: -7,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: CountText(
                              _unreadNotifications > 99 ? '99+' : '$_unreadNotifications',
                              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                    ]),
                  ),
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
                (!_topDocked || !_barsVisible)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                setState(() {
                  _topDocked = true;
                  _barsVisible = true;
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
            var bars = _barsVisible;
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
            if (bars != _barsVisible || top != _topDocked) {
              setState(() {
                _barsVisible = bars;
                _topDocked = top;
              });
            }
          }
          return false;
        },
        child: ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(
            dragDevices: {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.stylus,
              PointerDeviceKind.invertedStylus,
            },
          ),
          child: EdgeSwipeOpener(
          controller: _pageController,
          onOpen: () => showSidePanel<void>(
            context,
            (_) => _noticesScreen(l10n),
          ),
          child: PageView(
            controller: _pageController,
            physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
            pageSnapping: true,
            allowImplicitScrolling: true,
            onPageChanged: (index) => setState(() {
              _currentIndex = index;
              _topDocked = true;
            }),
            children: TabPageTransition.wrap(_pageController, _pages),
          ),
        ),
        ),
      ),
      bottomNavigationBar: HidingBottomBar(
        // بيستخبى بالتزحلق لتحت (ارتفاعه ثابت)، فالصفحة مش بتتقاس من الأول وإنت بتسحب.
        visible: _barsVisible,
        child: FinanceBottomNavigationBar(currentIndex: _currentIndex, onTap: _selectPage, items: navItems),
      ),
    );
  }
}
