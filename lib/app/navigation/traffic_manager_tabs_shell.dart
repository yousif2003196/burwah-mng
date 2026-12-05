import 'package:flutter/material.dart';

import 'package:barwah_app/app/navigation/tab_shell_bars.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_all_requests_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_complaints_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_home_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_more_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_supervisors_screen.dart';

/// Traffic manager (SupervisorOfGovernorate) shell, same layout as the head
/// supervisor's for one governorate. Tabs: Home (default), Supervisors,
/// All requests (badge), Complaints (badge), More.
class TrafficManagerTabsShell extends StatefulWidget {
  const TrafficManagerTabsShell({super.key, required this.onLogout, this.onSwitchSection});

  final VoidCallback onLogout;

  /// Admin only: return to the section picker.
  final VoidCallback? onSwitchSection;

  @override
  State<TrafficManagerTabsShell> createState() => _TrafficManagerTabsShellState();
}

class _TrafficManagerTabsShellState extends State<TrafficManagerTabsShell>
    with TabShellBars<TrafficManagerTabsShell> {
  static const _moreTab = 4;
  late final PageController _pageController = PageController();
  int _currentIndex = 0;
  int _waiting = 0;
  int _complaints = 0;

  @override
  void initState() {
    super.initState();
    SupervisorScope.ensureLoaded();
  }

  @override
  void dispose() {
    _pageController.dispose();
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

  void _onWaiting(int count) {
    if (mounted && count != _waiting) setState(() => _waiting = count);
  }

  void _onComplaints(int count) {
    if (mounted && count != _complaints) setState(() => _complaints = count);
  }

  @override
  Widget build(BuildContext context) {
    final navItems = [
      FinanceNavigationItem(icon: Icons.dashboard_outlined, label: tr(context, 'الرئيسية', 'Home')),
      FinanceNavigationItem(icon: Icons.people_outline, label: tr(context, 'المشرفين', 'Supervisors')),
      FinanceNavigationItem(icon: Icons.assignment_outlined, label: tr(context, 'كل الطلبات', 'All requests'), badgeCount: _waiting),
      FinanceNavigationItem(icon: Icons.shield_outlined, label: tr(context, 'الشكاوى', 'Complaints'), badgeCount: _complaints),
      FinanceNavigationItem(icon: Icons.more_horiz, label: tr(context, 'المزيد', 'More')),
    ];
    final titles = [
      tr(context, 'الرئيسية', 'Home'),
      tr(context, 'المشرفين', 'Supervisors'),
      tr(context, 'كل الطلبات', 'All requests'),
      tr(context, 'الشكاوى', 'Complaints'),
      tr(context, 'المزيد', 'More'),
    ];
    final pages = [
      TmHomeScreen(onCounts: (waiting, complaints) {
        _onWaiting(waiting);
        _onComplaints(complaints);
      }),
      const TmSupervisorsScreen(),
      TmAllRequestsScreen(onWaitingCount: _onWaiting),
      TmComplaintsScreen(onOpenCount: _onComplaints),
      TmMoreScreen(onLogout: widget.onLogout),
    ];

    return ValueListenableBuilder<SupervisorScope?>(
      valueListenable: SupervisorScope.current,
      builder: (context, scope, _) {
        final gov = scope == null ? '' : (isArabic(context) ? scope.governorate : (scope.governorateEn.isEmpty ? scope.governorate : scope.governorateEn));
        return Scaffold(
          backgroundColor: AppColors.scaffold,
          extendBody: true,
          appBar: RollingAppBar(
            docked: topDocked,
            bar: FinancePageAppBar(
              title: titles[_currentIndex],
              subtitle: gov.isEmpty
                  ? tr(context, 'مدير الحركة', 'Traffic manager')
                  : tr(context, 'مدير الحركة · محافظة $gov', 'Traffic manager · $gov'),
              showProfileButton: _currentIndex != _moreTab,
              onProfilePressed: () => _selectPage(_moreTab),
              additionalActions: [
                if (widget.onSwitchSection != null) SwitchSectionButton(onPressed: widget.onSwitchSection!),
                IconButton(
                  tooltip: tr(context, 'المحادثات', 'Chats'),
                  onPressed: () => pushPage<void>(context, const AccountConversationsScreen(accountId: 'traffic')),
                  icon: const AccountChatUnreadBadge(accountId: 'traffic', child: MotionIcon(Icons.chat_bubble_outline)),
                ),
                IconButton(
                  tooltip: tr(context, 'الإشعارات', 'Notifications'),
                  onPressed: () => pushPage<void>(context, ServerNotificationsScreen(title: tr(context, 'الإشعارات', 'Notifications'))),
                  icon: ValueListenableBuilder<int>(
                    valueListenable: RealtimeHub.instance.unread,
                    builder: (_, unread, __) => Badge(
                      isLabelVisible: unread > 0,
                      label: Text(unread > 99 ? '99+' : '$unread'),
                      child: const MotionIcon(Icons.notifications_none_outlined),
                    ),
                  ),
                ),
              ],
            ),
          ),
          body: NotificationListener<Notification>(
            onNotification: handleBarsNotification,
            child: PageView(
              controller: _pageController,
              allowImplicitScrolling: true,
              onPageChanged: (index) => setState(() {
                _currentIndex = index;
                topDocked = true;
              }),
              children: TabPageTransition.wrap(_pageController, pages),
            ),
          ),
          bottomNavigationBar: HidingBottomBar(
            visible: barsVisible,
            child: FinanceBottomNavigationBar(currentIndex: _currentIndex, onTap: _selectPage, items: navItems),
          ),
        );
      },
    );
  }
}
