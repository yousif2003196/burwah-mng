import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:barwah_app/app/navigation/tab_shell_bars.dart';

import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/datasources/admin_security_store.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_decisions_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_more_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_overview_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_platform_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_team_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_top_bar.dart';
import 'package:barwah_app/features/auth/domain/entities/app_section.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/presentation/screens/local_event_inbox_screen.dart';

/// General admin account shell: one system with five tabs
/// (Home / Decisions / Platform / Team / More), with top and bottom bars that
/// hide when scrolling down and reappear when scrolling up.
class AdminTabsShell extends StatefulWidget {
  final VoidCallback onLogout;

  /// Opens a supervisor section "as the supervisor" on top of the admin
  /// account; the section's switch button returns here.
  final ValueChanged<AppSection>? onOpenSection;

  /// Kept for compatibility; the admin no longer goes through the section
  /// picker, so the shell ignores it.
  final VoidCallback? onSwitchSection;

  const AdminTabsShell({
    super.key,
    required this.onLogout,
    this.onOpenSection,
    this.onSwitchSection,
  });

  @override
  State<AdminTabsShell> createState() => _AdminTabsShellState();
}

/// Tab indexes of the admin shell.
abstract final class AdminTab {
  static const home = 0;
  static const decisions = 1;
  static const platform = 2;
  static const team = 3;
  static const more = 4;
}

class _AdminTabsShellState extends State<AdminTabsShell>
    with TabShellBars<AdminTabsShell> {
  final _controller = PageController();
  final _decisionsTab = ValueNotifier<int>(0);
  int _index = 0;
  int _unread = 0;
  Timer? _idleTimer;
  Duration _idleLimit = const Duration(minutes: 10);

  @override
  void initState() {
    super.initState();
    LocalEventStore.revision.addListener(_loadUnread);
    AdminSecurityStore.revision.addListener(_loadIdleLimit);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    _loadUnread();
    _loadIdleLimit();
  }

  Future<void> _loadIdleLimit() async {
    try {
      final minutes = await AdminSecurityStore().idleMinutes();
      _idleLimit = Duration(minutes: minutes < 1 ? 10 : minutes);
    } catch (_) {
      _idleLimit = const Duration(minutes: 10);
    }
    _resetIdleTimer();
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent || event is PointerMoveEvent) {
      _resetIdleTimer();
    }
  }

  /// Resets the idle timer on any touch; when it fires, the admin is signed out
  /// automatically.
  void _resetIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleLimit, () {
      if (mounted) widget.onLogout();
    });
  }

  Future<void> _loadUnread() async {
    try {
      final events = await LocalEventStore().getEvents('admin');
      if (!mounted) return;
      setState(() => _unread = events.where((event) => !event.isRead).length);
    } catch (_) {
      // Keep the counter as is if reading fails.
    }
  }

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_loadUnread);
    AdminSecurityStore.revision.removeListener(_loadIdleLimit);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _idleTimer?.cancel();
    _controller.dispose();
    _decisionsTab.dispose();
    super.dispose();
  }

  void _selectPage(int index) {
    if (index == _index) return;
    setState(() {
      _index = index;
      barsVisible = true;
    });
    animateToTab(_controller, index);
  }

  /// The overview was written for the old tabs
  /// (0 home, 1 users, 2 escalations, 3 finance, 4 more); map them to the new
  /// places without touching the overview itself.
  void _openFromOverview(int oldTab) {
    switch (oldTab) {
      case 1:
        _selectPage(AdminTab.team);
      case 2:
        _decisionsTab.value = 0;
        _selectPage(AdminTab.decisions);
      case 3:
        _decisionsTab.value = 1;
        _selectPage(AdminTab.decisions);
      case 4:
        _selectPage(AdminTab.more);
      default:
        _selectPage(AdminTab.home);
    }
  }

  void _openSection(AppSection section) {
    final open = widget.onOpenSection;
    if (open != null) open(section);
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => LocalEventInboxScreen(
          recipient: 'admin',
          title: adminText(routeContext, ar: 'الإشعارات', en: 'Notifications'),
        ),
      ),
    );
  }

  List<Widget> get _pages => [
        AdminOverviewScreen(onOpenTab: _openFromOverview),
        AdminDecisionsScreen(tab: _decisionsTab),
        AdminPlatformScreen(onOpenSection: _openSection),
        AdminTeamScreen(onOpenSection: _openSection),
        AdminMoreScreen(onLogout: widget.onLogout),
      ];

  @override
  Widget build(BuildContext context) {
    final titles = [
      adminText(context, ar: 'الرئيسية', en: 'Home'),
      adminText(context, ar: 'القرارات', en: 'Decisions'),
      adminText(context, ar: 'المنصة', en: 'Platform'),
      adminText(context, ar: 'الفريق', en: 'Team'),
      adminText(context, ar: 'المزيد', en: 'More'),
    ];
    const icons = [
      Icons.dashboard_outlined,
      Icons.gavel_rounded,
      Icons.storefront_outlined,
      Icons.groups_2_outlined,
      Icons.tune_rounded,
    ];
    final navItems = [
      for (var i = 0; i < titles.length; i++)
        FinanceNavigationItem(icon: icons[i], label: titles[i]),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: topDocked,
        toolbarHeight: AdminTopBar.height,
        badge: const UnreadEventsDot(recipient: 'admin'),
        bar: AdminTopBar(
                title: titles[_index],
                unread: _unread,
                onProfile: () => _selectPage(AdminTab.more),
                onLogout: widget.onLogout,
                onNotifications: _openNotifications,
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
          controller: _controller,
          onOpen: () => showSidePanel<void>(
            context,
            (panelContext) => LocalEventInboxScreen(
              recipient: 'admin',
              title: adminText(panelContext, ar: 'الإشعارات', en: 'Notifications'),
            ),
          ),
          child: PageView(
            controller: _controller,
            physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
            onPageChanged: (index) => setState(() {
              _index = index;
              topDocked = true;
            }),
            children: TabPageTransition.wrap(
              _controller,
              _pages,
            ),
          ),
        ),
        ),
      ),
      bottomNavigationBar: HidingBottomBar(
        // Hides by sliding down (its height stays fixed), so the page isn't
        // re-measured while dragging.
        visible: barsVisible,
        child: FinanceBottomNavigationBar(
              currentIndex: _index,
              onTap: _selectPage,
              items: navItems,
            ),
      ),
    );
  }
}
