import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/scope_pending_notice.dart';
import 'package:barwah_app/app/navigation/tab_shell_bars.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/merchants/presentation/controllers/merchants_cubit.dart';
import 'package:barwah_app/features/merchants/presentation/screens/ads_management_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_withdrawals_review_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_profile_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_registration_review_screen.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchants_dashboard_screen.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/local_event_inbox_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/server_notifications_screen.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
class MerchantsTabsShell extends StatefulWidget {
  final VoidCallback onLogout;

  /// Admin only: return to the section picker.
  final VoidCallback? onSwitchSection;

  const MerchantsTabsShell({
    super.key,
    required this.onLogout,
    this.onSwitchSection,
  });

  @override
  State<MerchantsTabsShell> createState() => _MerchantsTabsShellState();
}

class _MerchantsTabsShellState extends State<MerchantsTabsShell>
    with TabShellBars<MerchantsTabsShell> {
  final LocalEventStore _eventStore = LocalEventStore();
  late final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // منطقة العمل لسه متحددتش: بانر «تواصل مع مديرك».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScopePendingNotice.watch(context);
    });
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

  /// Real account: server notifications; the local ones are for the demo mode
  /// only.
  Widget _noticesScreen(AppLocalizations l10n) => AuthSession.isSignedIn
      ? ServerNotificationsScreen(title: l10n.productNotificationsTitle)
      : LocalEventInboxScreen(
          recipient: 'merchant',
          title: l10n.productNotificationsTitle,
        );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final navItems = [
      FinanceNavigationItem(
          icon: Icons.storefront_outlined, label: l10n.navMerchants),
      FinanceNavigationItem(
          icon: Icons.inventory_2_outlined,
          label: l10n.localeName.startsWith('ar') ? 'المنتجات' : 'Products'),
      FinanceNavigationItem(
        icon: Icons.receipt_long_outlined,
        label: l10n.navFinancialRequests,
      ),
      FinanceNavigationItem(
        icon: Icons.how_to_reg_outlined,
        label: l10n.localeName.startsWith('ar')
            ? 'تسجيل التجار'
            : 'Registrations',
      ),
      FinanceNavigationItem(icon: Icons.person_outline, label: l10n.navAccount),
    ];
    final titles = [
      l10n.navMerchants,
      l10n.localeName.startsWith('ar') ? 'منتجات التجار' : 'Merchant products',
      l10n.navFinancialRequests,
      l10n.localeName.startsWith('ar') ? 'تسجيل التجار' : 'Registrations',
      l10n.navAccount,
    ];
    final pages = [
      BlocProvider(
        create: (_) => sl<MerchantsCubit>()..loadMerchants(),
        child: MerchantsDashboardScreen(
          showAppBar: false,
          onProfileTap: () => _selectPage(4),
        ),
      ),
      const AdsManagementScreen(),
      const MerchantWithdrawalsReviewScreen(),
      const MerchantRegistrationReviewScreen(),
      MerchantProfileScreen(
        onLogout: widget.onLogout,
        onSupervisedMerchantsTap: () => _selectPage(0),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: topDocked,
        badge: const UnreadEventsDot(recipient: 'merchant'),
        bar: FinancePageAppBar(
                title: titles[_currentIndex],
                subtitle: l10n.merchantSupervisorRoleBadge,
                showProfileButton: _currentIndex == 0,
                onProfilePressed: () => _selectPage(4),
                additionalActions: [
                  if (widget.onSwitchSection != null)
                    SwitchSectionButton(onPressed: widget.onSwitchSection!),
                  IconButton(
                    tooltip: l10n.productChatsTitle,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccountConversationsScreen(accountId: 'merchant'),
                      ),
                    ),
                    icon: const AccountChatUnreadBadge(accountId: 'merchant', child: MotionIcon(Icons.chat_bubble_outline)),
                  ),
                  IconButton(
                    tooltip: l10n.productNotificationsTitle,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _noticesScreen(l10n),
                      ),
                    ),
                    icon: ValueListenableBuilder<int>(
                      // Real account: the live server notifications counter;
                      // the local one is for the demo mode only.
                      valueListenable: AuthSession.isSignedIn ? RealtimeHub.instance.unread : LocalEventStore.revision,
                      builder: (context, live, _) => FutureBuilder(
                        future: AuthSession.isSignedIn ? null : _eventStore.getEvents('merchant'),
                        builder: (context, snapshot) {
                          final unreadCount = AuthSession.isSignedIn
                              ? live
                              : snapshot.data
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
}
