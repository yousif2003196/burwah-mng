import 'package:flutter/material.dart';

import 'package:barwah_app/app/navigation/tab_shell_bars.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_providers_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_rides_profile_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_rides_screen.dart';

/// واجهة مشرف وصلني: الحساب، مقدمي خدمة وصلني، والطلبات (الافتراضية).
class WasalnyRidesTabsShell extends StatefulWidget {
  const WasalnyRidesTabsShell({super.key, required this.onLogout, this.onSwitchSection});

  final VoidCallback onLogout;

  /// للأدمن / الأدوار المتعددة: الرجوع لاختيار القسم.
  final VoidCallback? onSwitchSection;

  @override
  State<WasalnyRidesTabsShell> createState() => _WasalnyRidesTabsShellState();
}

class _WasalnyRidesTabsShellState extends State<WasalnyRidesTabsShell> with TabShellBars<WasalnyRidesTabsShell> {
  static const _home = 2;
  late final PageController _pageController = PageController(initialPage: _home);
  int _currentIndex = _home;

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

  @override
  Widget build(BuildContext context) {
    final navItems = [
      FinanceNavigationItem(icon: Icons.person_outline, label: 'الحساب'),
      FinanceNavigationItem(icon: Icons.directions_car_outlined, label: 'مقدمي الخدمة'),
      FinanceNavigationItem(icon: Icons.local_taxi_outlined, label: 'الطلبات'),
    ];
    final titles = ['حسابي', 'طلبات انضمام وصلني', 'طلبات وصلني والمطار'];
    final pages = [
      WasalnyRidesProfileScreen(onLogout: widget.onLogout),
      const WasalnyProvidersScreen(),
      const WasalnyRidesScreen(),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: topDocked,
        bar: FinancePageAppBar(
          title: titles[_currentIndex],
          subtitle: _currentIndex == 0 ? null : 'مشرف وصلني',
          showProfileButton: _currentIndex != 0,
          onProfilePressed: () => _selectPage(0),
          showBackButton: _currentIndex == 0,
          onBackPressed: () => _selectPage(_home),
          additionalActions: [
            if (widget.onSwitchSection != null) SwitchSectionButton(onPressed: widget.onSwitchSection!),
            IconButton(
              tooltip: 'الإشعارات',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const ServerNotificationsScreen(title: 'إشعارات مشرف وصلني'),
              )),
              icon: ValueListenableBuilder<int>(
                valueListenable: RealtimeHub.instance.unread,
                builder: (_, live, __) => Badge(
                  isLabelVisible: live > 0,
                  label: Text(live > 99 ? '99+' : '$live'),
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
  }
}
