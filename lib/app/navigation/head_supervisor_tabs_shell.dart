import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:barwah_app/app/navigation/tab_shell_bars.dart';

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

class _HeadSupervisorTabsShellState extends State<HeadSupervisorTabsShell>
    with TabShellBars<HeadSupervisorTabsShell> {
  final _events = LocalEventStore();
  late final PageController _pageController = PageController();
  static const List<Widget> _pages = [
    HeadSupervisorOverviewScreen(),
    HeadSupervisorSupervisorsScreen(),
    HeadSupervisorRequestsScreen(),
    HeadSupervisorComplaintsScreen(),
    // Admin tools and general notifications (moved here from the profile).
    HeadSupervisorMoreScreen(),
  ];
  int _currentIndex = 0;
  int _unreadNotifications = 0;

  void _selectPage(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      barsVisible = true;
    });
    animateToTab(_pageController, index);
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
        // Always docked for the head of supervisors: rolling the bar hid it and
        // changed the content height abruptly while scrolling (a jump), and it
        // only came back at the top of the page.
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
        onNotification: handleBarsNotification,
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
              topDocked = true;
            }),
            children: TabPageTransition.wrap(_pageController, _pages),
          ),
        ),
        ),
      ),
      bottomNavigationBar: HidingBottomBar(
        // Hides by sliding down (its height stays fixed), so the page isn't
        // re-measured while dragging.
        visible: barsVisible,
        child: FinanceBottomNavigationBar(currentIndex: _currentIndex, onTap: _selectPage, items: navItems),
      ),
    );
  }
}
