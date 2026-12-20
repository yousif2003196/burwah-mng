import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/my_finance_decisions_screen.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/audit_log_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/change_password_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/deal_review_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/used_orders_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/escalations_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/permissions_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/products_chats_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/reports_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/wallet_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/supervisor_wallet/data/supervisor_wallet_api.dart';

/// منطقة المشرف في سطر واحد.
String supervisorArea(BuildContext context) {
  final scope = SupervisorScope.current.value;
  if (scope == null) return '';
  return isArabic(context) || scope.governorateEn.isEmpty ? scope.governorate : scope.governorateEn;
}

String percentText(double? value) => value == null ? '—' : '${value.round()}%';

/// دقايق لحد ساعتين، وبعدها ساعات.
String durationText(BuildContext context, double? minutes) {
  if (minutes == null) return '—';
  if (minutes < 120) return tr(context, '${minutes.round()} دقيقة', '${minutes.round()} min');
  return tr(context, '${(minutes / 60).round()} ساعة', '${(minutes / 60).round()} h');
}

Future<void> confirmLogout(BuildContext context, VoidCallback onLogout) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(tr(context, 'تسجيل الخروج', 'Log out')),
      content: Text(tr(context, 'متأكد إنك عايز تخرج من حسابك؟', 'Are you sure you want to log out?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(tr(context, 'إلغاء', 'Cancel'))),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: Text(tr(context, 'خروج', 'Log out')),
        ),
      ],
    ),
  );
  if (confirmed == true) onLogout();
}

/// تاب الحساب: البيانات، المحفظة، أداء آخر 30 يوم، والروابط.
class AccountTab extends StatefulWidget {
  const AccountTab({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends State<AccountTab> with AutomaticKeepAliveClientMixin {
  final _api = sl<ProductsUnifiedApi>();
  late final _overview = RemoteCubit<ProductsOverview>(_api.overview)..load();
  late final _wallet = RemoteCubit<SupervisorWallet>(() => sl<SupervisorWalletApi>().wallet())..load();
  late final _recent =
      RemoteCubit<AuditPage>(() => _api.audit(condition: ConditionFilter.all, pageSize: 4))..load();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    productsRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    productsRevision.removeListener(_refresh);
    _overview.close();
    _wallet.close();
    _recent.close();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([_overview.load(), _wallet.load(), _recent.load()]);

  void _open(Widget page) => pushPage<void>(context, page);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const _ProfileCard(),
          if (context.can(Permission.withdraw)) _walletRow(),
          OpsSectionTitle(tr(context, 'أدائي في آخر 30 يوم', 'My last 30 days'), trailing: const SplitLegend()),
          _performance(),
          OpsCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Material(type: MaterialType.transparency, child: Column(children: _links())),
          ),
          OpsSectionTitle(
            tr(context, 'نشاطي الأخير', 'Recent activity'),
            trailing: TextButton(
              onPressed: () => _open(const AuditLogScreen()),
              child: Text(tr(context, 'الكل', 'All')),
            ),
          ),
          _activity(),
          OpsButton(
            label: tr(context, 'تسجيل الخروج', 'Log out'),
            icon: Icons.logout,
            kind: OpsButtonKind.danger,
            onPressed: () => confirmLogout(context, widget.onLogout),
          ),
        ],
      ),
    );
  }

  Widget _walletRow() => BlocBuilder<RemoteCubit<SupervisorWallet>, RemoteState<SupervisorWallet>>(
        bloc: _wallet,
        builder: (context, _) {
          final wallet = _wallet.data;
          return OpsCard(
            onTap: () async {
              await pushPage<void>(context, const WalletScreen());
              await _wallet.load();
            },
            child: Row(
              children: [
                Icon(Icons.account_balance_wallet_outlined, color: AppColors.ink),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr(context, 'رصيد المحفظة', 'Wallet balance'), style: cardMetaStyle),
                      Text(
                        wallet == null ? '—' : egp(context, wallet.available),
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.ink),
                      ),
                    ],
                  ),
                ),
                OpsBadge(tr(context, 'سحب', 'Withdraw'), tone: OpsTone.success),
                Icon(Icons.chevron_right, color: faintText),
              ],
            ),
          );
        },
      );

  Widget _performance() => BlocBuilder<RemoteCubit<ProductsOverview>, RemoteState<ProductsOverview>>(
        bloc: _overview,
        builder: (context, state) {
          if (state is RemoteFailed<ProductsOverview>) {
            return OpsErrorView(message: state.message, onRetry: _overview.load);
          }
          final o = _overview.data;
          return Column(
            children: [
              OpsCard(
                child: Column(
                  children: [
                    _SplitKpi(label: tr(context, 'إعلانات راجعتها', 'Ads reviewed'), split: o?.ads),
                    const SizedBox(height: 14),
                    _SplitKpi(label: tr(context, 'طلبات ترويج', 'Promotions'), split: o?.promotions),
                    const SizedBox(height: 14),
                    _SplitKpi(label: tr(context, 'شكاوى اتحلت', 'Complaints solved'), split: o?.complaints),
                  ],
                ),
              ),
              ProductsStatsRow(tiles: [
                ProductsStatTile(
                  value: percentText(o?.approvalRate),
                  label: tr(context, 'نسبة القبول', 'Acceptance rate'),
                ),
                ProductsStatTile(
                  value: durationText(context, o?.averageMinutes),
                  label: tr(context, 'متوسط وقت المراجعة', 'Average review time'),
                ),
              ]),
            ],
          );
        },
      );

  List<Widget> _links() => [
        OpsMenuTile(
          icon: Icons.recycling_outlined,
          title: tr(context, 'طلبات المستعمل', 'Used-goods orders'),
          hint: tr(context, 'وافق أو ارفض طلبات منطقتك خلال 24 ساعة', 'Approve or reject your area’s orders within 24 hours'),
          onTap: () => _open(const UsedOrdersScreen()),
        ),
        OpsMenuTile(
          icon: Icons.photo_camera_outlined,
          title: tr(context, 'مراجعة البيع بين المستخدمين', 'User deals review'),
          hint: tr(context, 'صور البائع والمشتري لطلبات منطقتك', 'Seller and buyer photos of your area’s orders'),
          onTap: () => _open(const DealReviewScreen()),
        ),
        OpsMenuTile(
          icon: Icons.bar_chart_outlined,
          title: tr(context, 'التقارير', 'Reports'),
          hint: tr(context, 'الأداء حسب الفترة والقسم، وتصدير CSV', 'By period and category, with CSV export'),
          onTap: () => _open(const ReportsScreen()),
        ),
        OpsMenuTile(
          icon: Icons.trending_up,
          title: tr(context, 'التصعيدات', 'Escalations'),
          hint: tr(context, 'اللي صعّدته ورد ${SupervisorScope.targetAr} عليه', 'What you escalated and the replies'),
          onTap: () => _open(const ProductsEscalationsScreen()),
        ),
        OpsMenuTile(
          icon: Icons.history,
          title: tr(context, 'سجل القرارات', 'Decision log'),
          onTap: () => _open(const AuditLogScreen()),
        ),
        OpsMenuTile(
          icon: Icons.payments_outlined,
          title: tr(context, 'قراراتي المالية', 'My finance requests'),
          hint: tr(context, 'الاستردادات اللي مستنية المالية', 'Refunds waiting for finance'),
          onTap: () => _open(const MyFinanceDecisionsScreen()),
        ),
        OpsMenuTile(
          icon: Icons.verified_user_outlined,
          title: tr(context, 'صلاحياتي', 'My permissions'),
          onTap: () => _open(const PermissionsScreen()),
        ),
        OpsMenuTile(
          icon: Icons.forum_outlined,
          title: tr(context, 'المحادثات والدعم', 'Chats and support'),
          onTap: () => _open(const ProductsChatsScreen()),
        ),
        OpsMenuTile(
          icon: Icons.lock_outline,
          title: tr(context, 'تغيير كلمة المرور', 'Change password'),
          onTap: () => _open(ChangePasswordScreen(onLogout: widget.onLogout)),
        ),
      ];

  Widget _activity() => BlocBuilder<RemoteCubit<AuditPage>, RemoteState<AuditPage>>(
        bloc: _recent,
        builder: (context, state) => switch (state) {
          RemoteLoaded<AuditPage>(:final data) when data.items.isEmpty =>
            OpsCard(child: Text(tr(context, 'لسه مفيش نشاط', 'No activity yet'), style: cardMetaStyle)),
          RemoteLoaded<AuditPage>(:final data) => OpsCard(child: AuditTimeline(items: data.items)),
          RemoteFailed<AuditPage>(:final message) => OpsErrorView(message: message, onRetry: _recent.load),
          _ => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        },
      );
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<SupervisorScope?>(
        valueListenable: SupervisorScope.current,
        builder: (context, scope, _) {
          final name = AuthSession.name.isEmpty ? tr(context, 'مشرف المنتجات', 'Products supervisor') : AuthSession.name;
          final area = supervisorArea(context);
          final manager = scope?.managerName ?? '';
          return OpsCard(
            dark: true,
            child: Row(
              children: [
                OpsAvatar(name: name, size: 56, dark: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: onDark)),
                      const SizedBox(height: 2),
                      Text(
                        [
                          tr(context, 'مشرف المنتجات (جديد ومستعمل)', 'Products supervisor (new and used)'),
                          if (area.isNotEmpty) area,
                        ].join(' · '),
                        style: TextStyle(fontSize: 12.5, height: 1.6, color: onDarkMuted),
                      ),
                      if (manager.isNotEmpty)
                        Text(
                          tr(context, '${SupervisorScope.targetAr}: $manager', 'Manager: $manager'),
                          style: TextStyle(fontSize: 12.5, height: 1.6, color: onDarkMuted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
}

class _SplitKpi extends StatelessWidget {
  const _SplitKpi({required this.label, required this.split});
  final String label;
  final SplitCount? split;

  @override
  Widget build(BuildContext context) {
    final s = split ?? const SplitCount();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: cardTitleStyle)),
            Text(split == null ? '—' : '${s.all}', style: cardPriceStyle),
          ],
        ),
        const SizedBox(height: 6),
        SplitBar(split: s),
        const SizedBox(height: 4),
        Text(splitText(context, s), style: cardMetaStyle),
      ],
    );
  }
}
