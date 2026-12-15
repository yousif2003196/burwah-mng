import 'package:flutter/material.dart';
import 'package:barwah_app/app/navigation/tab_shell_bars.dart';

import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_accounts_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_incoming_tab.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_reports_tab.dart';
import 'package:barwah_app/features/finance/presentation/screens/payouts_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_my_profile_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/finance_overview_screen.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_logout_gate.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/local_event_inbox_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
class FinanceTabsShell extends StatefulWidget {
  final VoidCallback onLogout;

  const FinanceTabsShell({super.key, required this.onLogout});

  @override
  State<FinanceTabsShell> createState() => _FinanceTabsShellState();
}

class _FinanceTabsShellState extends State<FinanceTabsShell>
    with TabShellBars<FinanceTabsShell> {
  final LocalEventStore _eventStore = LocalEventStore();
  late final PageController _pageController = PageController(initialPage: 4);
  int _currentIndex = 4;

  late final _pages = <Widget>[
    // التقارير، الحسابات، الوارد (شحن + عهدة)، الصرف (سحوبات + قرارات)، والرئيسية.
    const FinanceReportsTab(),
    const FinanceAccountsScreen(embedded: true),
    const FinanceIncomingTab(),
    const PayoutsScreen(embedded: true),
    FinanceOverviewScreen(onLogout: _guardedLogout),
  ];

  /// الخروج من قسم المالية بيعدّي على فحص قفل اليوم (المشرف المالي لازم يقفل يومه الأول).
  void _guardedLogout() => financeGuardedLogout(context, widget.onLogout);

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// الحساب الحقيقي: إشعارات السيرفر (حركات محفظة التطبيق، طلبات السحب والشحن، قرارات المدير التنفيذي،
  /// إيداعات العهدة)؛ المحلية للوضع التجريبي بس.
  Widget _noticesScreen(AppLocalizations l10n) => AuthSession.isSignedIn
      ? ServerNotificationsScreen(title: l10n.productNotificationsTitle)
      : LocalEventInboxScreen(recipient: 'finance', title: l10n.productNotificationsTitle);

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
    final title = switch (_currentIndex) {
      0 => Localizations.localeOf(context).languageCode == 'ar' ? 'التقارير' : 'Reports',
      1 => Localizations.localeOf(context).languageCode == 'ar' ? 'الحسابات' : 'Accounts',
      2 => Localizations.localeOf(context).languageCode == 'ar' ? 'الوارد' : 'Incoming',
      3 => Localizations.localeOf(context).languageCode == 'ar' ? 'الصرف' : 'Payouts',
      _ => l10n.navHome,
    };


    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: topDocked,
        badge: const UnreadEventsDot(recipient: 'finance'),
        bar: FinancePageAppBar(
                title: title,
                subtitle: _currentIndex == 4
                    ? l10n.cfoRole
                    : l10n.financialDepartment,
                showProfileButton: _currentIndex == 4,
                onProfilePressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FinanceMyProfileScreen(onLogout: _guardedLogout),
                  ),
                ),
                additionalActions: [
                  IconButton(
                    tooltip: l10n.productChatsTitle,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccountConversationsScreen(accountId: 'finance'),
                      ),
                    ),
                    icon: const AccountChatUnreadBadge(accountId: 'finance', child: MotionIcon(Icons.chat_bubble_outline)),
                  ),
                  IconButton(
                    tooltip: l10n.productNotificationsTitle,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _noticesScreen(l10n),
                      ),
                    ),
                    icon: ValueListenableBuilder<int>(
                      valueListenable: LocalEventStore.revision,
                      builder: (context, revision, _) => FutureBuilder(
                        future: _eventStore.getEvents('finance'),
                        builder: (context, snapshot) {
                          final unreadCount = snapshot.data
                                  ?.where((event) => !event.isRead)
                                  .length ??
                              0;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const MotionIcon(Icons.notifications_none_outlined),
                              if (unreadCount > 0)
                                Positioned(
                                  top: -7,
                                  right: -9,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 17,
                                      minHeight: 17,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.danger,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      unreadCount > 99
                                          ? '99+'
                                          : '$unreadCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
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
          ),
          child: PageView(
          controller: _pageController,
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
      bottomNavigationBar: HidingBottomBar(
        // Hides by sliding down (its height stays fixed), so the page isn't
        // re-measured while dragging.
        visible: barsVisible,
        child: FinanceBottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: _selectPage,
            ),
      ),
    );
  }
}
