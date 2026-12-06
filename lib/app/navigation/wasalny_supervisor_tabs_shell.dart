import 'dart:async';

import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/scope_pending_notice.dart';
import 'package:barwah_app/app/navigation/tab_shell_bars.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/widgets/rolling_app_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/unread_events_dot.dart';
import 'package:barwah_app/core/widgets/side_panel.dart';
import 'package:barwah_app/core/widgets/edge_swipe_opener.dart';
import 'package:barwah_app/core/widgets/switch_section_button.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_navigation.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_promotions_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_profile_screen.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/features/wasalny_supervisor/data/datasources/wasalny_ads_api_data_source.dart';
import 'package:barwah_app/features/wasalny_supervisor/data/repositories/wasalny_ads_repository_impl.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/usecases/get_wasalny_ads_usecase.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/usecases/update_wasalny_ad_status_usecase.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/controllers/wasalny_ads_cubit.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/controllers/wasalny_complaints_cubit.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_ads_review_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_complaints_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_reports_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_requests_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_supervisor_notifications_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class WasalnySupervisorTabsShell extends StatefulWidget {
  final VoidCallback onLogout;

  /// Admin only: return to the section picker.
  final VoidCallback? onSwitchSection;

  const WasalnySupervisorTabsShell({
    super.key,
    required this.onLogout,
    this.onSwitchSection,
  });

  @override
  State<WasalnySupervisorTabsShell> createState() =>
      _WasalnySupervisorTabsShellState();
}

class _WasalnySupervisorTabsShellState
    extends State<WasalnySupervisorTabsShell>
    with TabShellBars<WasalnySupervisorTabsShell> {
  // Tabs: profile · Wasalny requests · complaints · promotion · review.
  static const _reviewTab = 4;
  late final PageController _pageController = PageController(initialPage: _reviewTab);

  /// Complaints and escalations: a main tab with a counter for items needing a
  /// decision.
  late final WasalnyComplaintsCubit _complaintsCubit =
      sl<WasalnyComplaintsCubit>()..loadComplaints();
  StreamSubscription<dynamic>? _noticesSub;
  late final WasalnyAdsRepositoryImpl _repository = WasalnyAdsRepositoryImpl(
    dataSource: WasalnyAdsApiDataSource(
      apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'),
    ),
  );
  int _currentIndex = _reviewTab;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    // منطقة العمل لسه متحددتش: بانر «تواصل مع مديرك».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScopePendingNotice.watch(context);
    });
    LocalEventStore.revision.addListener(_refreshUnreadNotifications);
    // Any new notification (a new complaint or a head-of-supervisors decision)
    // refreshes the complaints and their counter.
    _noticesSub = RealtimeHub.instance.notifications.listen((_) => _complaintsCubit.refresh());
    RealtimeHub.instance.unread.addListener(_refreshUnreadNotifications);
    _refreshUnreadNotifications();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshUnreadNotifications();
  }

  Future<void> _refreshUnreadNotifications() async {
    if (AuthSession.isSignedIn) {
      final unread = RealtimeHub.instance.unread.value;
      if (mounted && unread != _unreadNotifications) {
        setState(() => _unreadNotifications = unread);
      }
      return;
    }
    try {
      final events = await LocalEventStore().getEvents('wasalny');
      if (!mounted) return;
      final unread = events.where((event) => !event.isRead).length;
      if (unread != _unreadNotifications) {
        setState(() => _unreadNotifications = unread);
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Wasalny navigation',
          context: ErrorDescription('while refreshing notification count'),
        ),
      );
    }
  }

  @override
  void dispose() {
    LocalEventStore.revision.removeListener(_refreshUnreadNotifications);
    RealtimeHub.instance.unread.removeListener(_refreshUnreadNotifications);
    _noticesSub?.cancel();
    _complaintsCubit.close();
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

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WasalnyComplaintsCubit, WasalnyComplaintsState>(
      bloc: _complaintsCubit,
      builder: (context, complaintsState) {
        final needsAction = complaintsState is WasalnyComplaintsLoaded
            ? complaintsState.complaints.where(WasalnyComplaintsScreen.needsAction).length
            : 0;
        return _buildShell(context, needsAction);
      },
    );
  }

  Widget _buildShell(BuildContext context, int complaintsNeedingAction) {
    final l10n = AppLocalizations.of(context)!;
    final navItems = [
      FinanceNavigationItem(
        icon: Icons.person_outline,
        label: l10n.productAccountTab,
      ),
      FinanceNavigationItem(
        icon: Icons.receipt_long_outlined,
        label: l10n.wasalnyRequestsTab,
      ),
      FinanceNavigationItem(
        icon: Icons.report_gmailerrorred_outlined,
        label: 'الشكاوى',
        badgeCount: complaintsNeedingAction,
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
    final titles = navItems.map((item) => item.label).toList();
    final pages = [
      ProductSupervisorProfileScreen(
        onLogout: widget.onLogout,
        auditActionKeyPrefix: 'wasalny_',
        showGenericComplaintsShortcut: false,
        conversationsAccountId: 'wasalny',
        additionalOperations: [
          _AccountShortcut(
            icon: Icons.bar_chart_outlined,
            title: l10n.productReportsTab,
            onTap: () => _openPage(const WasalnyReportsScreen()),
          ),
        ],
      ),
      const WasalnyRequestsScreen(),
      BlocProvider.value(
        value: _complaintsCubit,
        child: const WasalnyComplaintsScreen(embedded: true),
      ),
      const ProductPromotionsScreen(isWasalny: true),
      BlocProvider(
        create: (_) => WasalnyAdsCubit(
          getAds: GetWasalnyAdsUseCase(repository: _repository),
          updateAdStatus: UpdateWasalnyAdStatusUseCase(repository: _repository),
        )..loadAds(),
        child: const WasalnyAdsReviewScreen(),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      extendBody: true,
      appBar: RollingAppBar(
        docked: topDocked,
        badge: const UnreadEventsDot(recipient: 'wasalny'),
        bar: FinancePageAppBar(
                title: titles[_currentIndex],
                subtitle: l10n.wasalnySupervisorRoleBadge,
                showProfileButton: true,
                onProfilePressed: () => _selectPage(0),
                additionalActions: [
                    if (widget.onSwitchSection != null)
                      SwitchSectionButton(onPressed: widget.onSwitchSection!),
                    if (_currentIndex == _reviewTab) ...[
                        IconButton(
                          tooltip: l10n.productChatsTitle,
                          onPressed: () =>
                              _openPage(const AccountConversationsScreen(accountId: 'wasalny')),
                          icon: const AccountChatUnreadBadge(accountId: 'wasalny', child: MotionIcon(Icons.chat_bubble_outline)),
                        ),
                        IconButton(
                          tooltip: l10n.wasalnyNotificationsTitle,
                          onPressed: () => _openPage(
                            const WasalnySupervisorNotificationsScreen(),
                          ),
                          icon: _NotificationBell(
                            unreadCount: _unreadNotifications,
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
            (_) => const WasalnySupervisorNotificationsScreen(),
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

  void _openPage(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }
}

class _AccountShortcut extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _AccountShortcut({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        child: ListTile(
          leading: MotionIcon(icon, color: AppColors.ink),
          title: Text(title),
          trailing: const MotionIcon(Icons.arrow_forward_ios, size: 15),
          onTap: onTap,
        ),
      );
}

class _NotificationBell extends StatelessWidget {
  final int unreadCount;

  const _NotificationBell({required this.unreadCount});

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
