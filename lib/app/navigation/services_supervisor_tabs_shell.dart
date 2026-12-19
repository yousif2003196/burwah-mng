import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/scope_pending_notice.dart';
import 'package:barwah_app/app/navigation/tab_shell_bars.dart';

import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/local_event_inbox_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/service_department.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_rides_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_complaints_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_providers_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_requests_review_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_supervisor_profile_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// واجهة مشرف الخدمات، وهي نفسها واجهة مشرف وصلني ([wasalny]): نفس التبويبات والصلاحيات، وكل واحد على خدماته
/// (السيرفر بيقصر كل مشرف على قسمه). الفرق الوحيد تبويب الطلبات: مشاوير وصلني والمطار ليها نظامها (إلغاء ونشر).
class ServicesSupervisorTabsShell extends StatefulWidget {
  final VoidCallback onLogout;

  /// Admin only: return to the section picker.
  final VoidCallback? onSwitchSection;

  /// قسم وصلني والمطار (مشرف وصلني، أو الأدمن وهو بيتفرج على القسم ده).
  final bool wasalny;

  const ServicesSupervisorTabsShell({
    super.key,
    required this.onLogout,
    this.onSwitchSection,
    this.wasalny = false,
  });

  @override
  State<ServicesSupervisorTabsShell> createState() =>
      _ServicesSupervisorTabsShellState();
}

class _ServicesSupervisorTabsShellState
    extends State<ServicesSupervisorTabsShell>
    with TabShellBars<ServicesSupervisorTabsShell> {
  late final PageController _pageController = PageController(initialPage: 3);
  int _currentIndex = 3;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    ServiceDepartment.rides.value = widget.wasalny;
    // منطقة العمل لسه متحددتش: بانر «تواصل مع مديرك».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScopePendingNotice.watch(context);
    });
    LocalEventStore.revision.addListener(_refreshUnreadNotifications);
    _refreshUnreadNotifications();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshUnreadNotifications();
  }

  Future<void> _refreshUnreadNotifications() async {
    // Real account: the counter comes from server notifications (RealtimeHub)
    // only.
    if (AuthSession.isSignedIn) {
      if (_unreadNotifications != 0 && mounted) setState(() => _unreadNotifications = 0);
      return;
    }
    try {
      final events = await LocalEventStore().getEvents('services');
      if (!mounted) return;
      final unread = events.where((event) => !event.isRead).length;
      if (unread != _unreadNotifications) {
        setState(() => _unreadNotifications = unread);
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services supervisor navigation',
        context: ErrorDescription('while refreshing notification count'),
      ));
    }
  }

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_refreshUnreadNotifications);
    _pageController.dispose();
    ScopePendingNotice.stop();
    if (widget.wasalny) ServiceDepartment.rides.value = false;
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
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final navItems = [
      FinanceNavigationItem(
        icon: Icons.person_outline,
        label: l10n.productAccountTab,
      ),
      FinanceNavigationItem(
        icon: widget.wasalny ? Icons.directions_car_outlined : Icons.engineering_outlined,
        label: l10n.servicesProvidersTab,
      ),
      FinanceNavigationItem(
        icon: Icons.report_gmailerrorred_outlined,
        label: l10n.servicesComplaintsTab,
      ),
      FinanceNavigationItem(
        icon: widget.wasalny ? Icons.local_taxi_outlined : Icons.pending_actions_outlined,
        label: widget.wasalny ? (isArabic ? 'الطلبات' : 'Requests') : l10n.servicesReviewTab,
      ),
    ];
    final titles = navItems.map((item) => item.label).toList()
      ..[0] = l10n.servicesProfileTitle;
    if (widget.wasalny) {
      titles[1] = isArabic ? 'كباتن وصلني' : 'Wasalny captains';
      titles[3] = isArabic ? 'طلبات وصلني والمطار' : 'Wasalny & airport requests';
    }
    final pages = [
      ServicesSupervisorProfileScreen(onLogout: widget.onLogout),
      const ServicesProvidersScreen(),
      const ServicesComplaintsScreen(),
      if (widget.wasalny) const WasalnyRidesScreen() else const ServicesRequestsReviewScreen(),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: topDocked,
        badge: const UnreadEventsDot(recipient: 'services'),
        bar: FinancePageAppBar(
                title: titles[_currentIndex],
                subtitle: _currentIndex == 0
                    ? null
                    : (widget.wasalny ? ServiceDepartment.title(arabic: isArabic) : l10n.servicesSupervisorRoleBadge),
                showProfileButton: _currentIndex != 0,
                onProfilePressed: () => _selectPage(0),
                showBackButton: _currentIndex == 0,
                onBackPressed: () => _selectPage(3),
                additionalActions: [
                    if (widget.onSwitchSection != null)
                      SwitchSectionButton(onPressed: widget.onSwitchSection!),
                    if (_currentIndex == 3) ...[
                        IconButton(
                          tooltip: l10n.servicesChatsTitle,
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const AccountConversationsScreen(accountId: 'services'),
                            ),
                          ),
                          icon: const AccountChatUnreadBadge(accountId: 'services', child: MotionIcon(Icons.chat_bubble_outline)),
                        ),
                        IconButton(
                          tooltip: l10n.servicesNotificationsTitle,
                          onPressed: () => _showNotices(context, l10n),
                          icon: ValueListenableBuilder<int>(
                            valueListenable: RealtimeHub.instance.unread,
                            builder: (_, live, __) => _ServicesNotificationBell(
                              unreadCount: _unreadNotifications + live,
                            ),
                          ),
                        ),
                      ],
                  ],
              ),
      ),
      body: NotificationListener<Notification>(
        onNotification: handleBarsNotification,
        child: EdgeSwipeOpener(
          controller: _pageController,
          onOpen: () => showSidePanel<void>(
            context,
            (_) => _noticesScreen(l10n),
          ).then((_) => _refreshUnreadNotifications()),
          child: PageView(
          controller: _pageController,
          pageSnapping: true,
          allowImplicitScrolling: true,
          onPageChanged: (index) => setState(() {
              _currentIndex = index;
              topDocked = true;
            }),
          children: TabPageTransition.wrap(_pageController, pages),
        ),
        ),
      ),
      bottomNavigationBar: HidingBottomBar(
        // Hides by sliding down (its height stays fixed), so the page isn't
        // re-measured while dragging.
        visible: barsVisible,
        child: FinanceBottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: _selectPage,
              items: navItems,
            ),
      ),
    );
  }

  /// Real account: server notifications; the local ones are for the demo mode
  /// only.
  Widget _noticesScreen(AppLocalizations l10n) => AuthSession.isSignedIn
      ? ServerNotificationsScreen(title: l10n.servicesNotificationsTitle)
      : LocalEventInboxScreen(
          recipient: 'services',
          title: l10n.servicesNotificationsTitle,
        );

  void _showNotices(BuildContext context, AppLocalizations l10n) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _noticesScreen(l10n),
      ),
    ).then((_) => _refreshUnreadNotifications());
  }
}

class _ServicesNotificationBell extends StatelessWidget {
  final int unreadCount;

  const _ServicesNotificationBell({required this.unreadCount});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 28,
        height: 28,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Center(child: MotionIcon(Icons.notifications_none_outlined)),
            if (unreadCount > 0)
              Positioned(
                top: -5,
                right: -9,
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 17, minHeight: 17),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: AppColors.danger,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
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
      );
}
