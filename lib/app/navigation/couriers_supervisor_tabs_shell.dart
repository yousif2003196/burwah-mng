import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/scope_pending_notice.dart';

import 'package:barwah_app/app/navigation/tab_shell_bars.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/assign_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_applications_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_tickets_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cs_profile_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/live_map_screen.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';

/// Couriers supervisor (SupervisorForDelivery) shell. Tabs, right to left in
/// Arabic: Profile, Live map, Assign, Support (badge), Join (default).
class CouriersSupervisorTabsShell extends StatefulWidget {
  const CouriersSupervisorTabsShell({super.key, required this.onLogout, this.onSwitchSection});

  final VoidCallback onLogout;

  /// Admin only: return to the section picker.
  final VoidCallback? onSwitchSection;

  @override
  State<CouriersSupervisorTabsShell> createState() => _CouriersSupervisorTabsShellState();
}

class _CouriersSupervisorTabsShellState extends State<CouriersSupervisorTabsShell>
    with TabShellBars<CouriersSupervisorTabsShell> {
  static const _joinTab = 4;
  late final PageController _pageController = PageController(initialPage: _joinTab);
  int _currentIndex = _joinTab;
  int _newTickets = 0;

  @override
  void initState() {
    super.initState();
    // منطقة العمل لسه متحددتش: بانر «تواصل مع مديرك».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScopePendingNotice.watch(context);
    });
    SupervisorScope.ensureLoaded();
  }

  @override
  void dispose() {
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

  void _onNewTickets(int count) {
    if (mounted && count != _newTickets) setState(() => _newTickets = count);
  }

  @override
  Widget build(BuildContext context) {
    final navItems = [
      FinanceNavigationItem(icon: Icons.person_outline, label: tr(context, 'الحساب', 'Account')),
      FinanceNavigationItem(icon: Icons.map_outlined, label: tr(context, 'المتابعة', 'Live')),
      FinanceNavigationItem(icon: Icons.inventory_2_outlined, label: tr(context, 'الإسناد', 'Assign')),
      FinanceNavigationItem(icon: Icons.headset_mic_outlined, label: tr(context, 'الدعم', 'Support'), badgeCount: _newTickets),
      FinanceNavigationItem(icon: Icons.how_to_reg_outlined, label: tr(context, 'الانضمام', 'Join')),
    ];
    final titles = [
      tr(context, 'حسابي', 'My account'),
      tr(context, 'المتابعة اللحظية', 'Live tracking'),
      tr(context, 'إسناد الطلبات', 'Assign orders'),
      tr(context, 'تذاكر الدعم', 'Support tickets'),
      tr(context, 'طلبات الانضمام', 'Join requests'),
    ];
    final pages = [
      CouriersSupervisorProfileScreen(onLogout: widget.onLogout),
      const LiveMapScreen(),
      const AssignScreen(),
      CourierTicketsScreen(onNewCount: _onNewTickets),
      const CourierApplicationsScreen(),
    ];

    return ValueListenableBuilder<SupervisorScope?>(
      // Rebuilds once the scope loads so permission-gated buttons settle.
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
              subtitle: scope?.isGeneral ?? false
                  ? tr(context, 'مشرف المناديب العام', 'General couriers supervisor')
                  : gov.isEmpty
                  ? tr(context, 'مشرف المناديب', 'Couriers supervisor')
                  : tr(context, 'مشرف المناديب · محافظة $gov', 'Couriers supervisor · $gov'),
              showProfileButton: _currentIndex != 0,
              onProfilePressed: () => _selectPage(0),
              showBackButton: _currentIndex == 0,
              onBackPressed: () => _selectPage(_joinTab),
              additionalActions: [
                if (widget.onSwitchSection != null) SwitchSectionButton(onPressed: widget.onSwitchSection!),
                IconButton(
                  tooltip: tr(context, 'المحادثات', 'Chats'),
                  onPressed: () => pushPage<void>(context, const AccountConversationsScreen(accountId: 'couriers')),
                  icon: const AccountChatUnreadBadge(accountId: 'couriers', child: MotionIcon(Icons.chat_bubble_outline)),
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
              // The live map handles its own pan gestures.
              physics: _currentIndex == 1 ? const NeverScrollableScrollPhysics() : null,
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
