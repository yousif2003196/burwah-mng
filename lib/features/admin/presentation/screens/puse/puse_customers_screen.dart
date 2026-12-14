import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_users_directory_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_frozen_accounts_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';

/// PUSE — العملاء والتقييمات (المرحلة 6، من السيرفر):
/// العملاء: أرقامهم الحقيقية + دليل العملاء (بحث، تفاصيل، تواصل، تجميد من محافظهم).
/// التقييمات: تقييمات المتاجر وتقييمات الإعلانات، فلتر الضعيفة (نجمتين أو أقل)، وحذف المسيء مع إشعار للمقيّم.
class PuseCustomersScreen extends StatefulWidget {
  const PuseCustomersScreen({super.key});

  @override
  State<PuseCustomersScreen> createState() => _PuseCustomersScreenState();
}

class _PuseCustomersScreenState extends State<PuseCustomersScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: AdminSegmentedTabs(
          labels: [
            adminText(context, ar: 'العملاء', en: 'Customers'),
            adminText(context, ar: 'التقييمات', en: 'Reviews'),
          ],
          icons: const [Icons.people_outline, Icons.reviews_outlined],
          selected: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
      ),
      Expanded(child: _tab == 0 ? const _CustomersTab() : const _ReviewsTab()),
    ]);
  }
}

class _CustomersTab extends StatefulWidget {
  const _CustomersTab();

  @override
  State<_CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends State<_CustomersTab> {
  final _api = AdminUsersApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<AdminUsersStats>(_api.stats)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<AdminUsersStats>(
      cubit: _cubit,
      builder: (context, s) => [
        AdminStatGrid(cards: [
          AdminStatCard(
            icon: Icons.people_outline,
            label: adminText(context, ar: 'العملاء', en: 'Customers'),
            value: '${s.customers}',
            note: adminText(context, ar: 'من ${s.total} حساب', en: 'of ${s.total} accounts'),
            color: AppColors.info,
          ),
          AdminStatCard(
            icon: Icons.person_add_alt_1_outlined,
            label: adminText(context, ar: 'جداد آخر 7 أيام', en: 'New in 7 days'),
            value: '${s.new7Days}',
            note: adminText(context, ar: 'النهارده ${s.newToday}', en: 'Today ${s.newToday}'),
            color: AppColors.success,
          ),
          AdminStatCard(
            icon: Icons.block_outlined,
            label: adminText(context, ar: 'مجمّدين', en: 'Frozen'),
            value: '${s.frozen}',
            color: AppColors.danger,
          ),
          AdminStatCard(
            icon: Icons.money_off_csred_outlined,
            label: adminText(context, ar: 'الكاش مقفول عليهم', en: 'Cash blocked'),
            value: '${s.cashBlocked}',
            color: AppColors.warning,
          ),
        ]),
        const SizedBox(height: 12),
        AdminListRow(
          icon: Icons.manage_search_rounded,
          color: AppColors.info,
          title: adminText(context, ar: 'دليل العملاء', en: 'Customers directory'),
          subtitle: adminText(context,
              ar: 'بحث بالاسم والموبايل والإيميل، والتفاصيل الكاملة، والتواصل',
              en: 'Search by name, phone or email, full details and contact'),
          onTap: () => pushAdminPage(context, const AdminUsersDirectoryScreen(initialType: 'customers')),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.ac_unit_rounded,
          color: AppColors.danger,
          title: adminText(context, ar: 'الحسابات المجمّدة', en: 'Frozen accounts'),
          subtitle: adminText(context,
              ar: 'مين جمّد كل حساب، إمتى، والسبب، وفك التجميد', en: 'Who froze each account, when and why, and unfreeze'),
          onTap: () => pushAdminPage(context, const PuseFrozenAccountsScreen()),
        ),
      ],
    );
  }
}

class _ReviewsTab extends StatefulWidget {
  const _ReviewsTab();

  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  static const _kinds = ['store', 'ad'];
  int _kind = 0;
  bool _low = true;
  String _q = '';

  late final _cubit = RemoteCubit<(PlatformJson, PlatformPage)>(
    () => loadBoth(_api.reviewsSummary(), _api.reviews(kind: _kinds[_kind], rating: _low ? 'low' : 'all', q: _q)),
  )..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set(VoidCallback change) {
    setState(change);
    _cubit.load();
  }

  Future<void> _delete(PlatformJson r) async {
    final reason = await askAdminText(context,
        title: adminText(context, ar: 'حذف التقييم', en: 'Delete review'),
        hint: adminText(context, ar: 'السبب (بيوصل للمقيّم)', en: 'Reason (sent to the reviewer)'),
        body: '${r.integer('rating')}★ — ${r.str('comment')}',
        confirm: adminText(context, ar: 'حذف', en: 'Delete'),
        minLength: 3,
        danger: true);
    if (reason == null || !mounted) return;
    final result = await _api.deleteReview(r.str('kind'), r.integer('id'), reason);
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(children: [
          AdminFilterBar(
            labels: [
              adminText(context, ar: 'المتاجر', en: 'Stores'),
              adminText(context, ar: 'الإعلانات', en: 'Ads'),
            ],
            selected: _kind,
            onSelected: (i) => _set(() => _kind = i),
          ),
          const SizedBox(height: 8),
          AdminFilterBar(
            labels: [
              adminText(context, ar: 'الضعيفة (★2 وأقل)', en: 'Low (★2 or less)'),
              adminText(context, ar: 'الكل', en: 'All'),
            ],
            selected: _low ? 0 : 1,
            onSelected: (i) => _set(() => _low = i == 0),
          ),
          const SizedBox(height: 8),
          AdminSearchField(
            hint: adminText(context, ar: 'في التعليق أو اسم المقيّم أو المتجر/الإعلان', en: 'Comment, reviewer or store/ad'),
            onChanged: (v) {
              _q = v;
              _cubit.load();
            },
          ),
        ]),
      ),
      Expanded(
        child: AdminRemoteView<(PlatformJson, PlatformPage)>(
          cubit: _cubit,
          builder: (context, data) {
            final (s, page) = data;
            return [
              AdminStatGrid(cards: [
                AdminStatCard(
                  icon: Icons.storefront_outlined,
                  label: adminText(context, ar: 'تقييمات المتاجر', en: 'Store reviews'),
                  value: '${s.integer('store')}',
                  note: adminText(context,
                      ar: 'المتوسط ${s.dbl('storeAverage').toStringAsFixed(1)}★ • ضعيفة ${s.integer('storeLow')}',
                      en: 'Avg ${s.dbl('storeAverage').toStringAsFixed(1)}★ • low ${s.integer('storeLow')}'),
                  color: AppColors.info,
                ),
                AdminStatCard(
                  icon: Icons.sell_outlined,
                  label: adminText(context, ar: 'تقييمات الإعلانات', en: 'Ad reviews'),
                  value: '${s.integer('ad')}',
                  note: adminText(context,
                      ar: 'المتوسط ${s.dbl('adAverage').toStringAsFixed(1)}★ • ضعيفة ${s.integer('adLow')}',
                      en: 'Avg ${s.dbl('adAverage').toStringAsFixed(1)}★ • low ${s.integer('adLow')}'),
                  color: AppColors.purple,
                ),
              ]),
              const SizedBox(height: 12),
              AdminSectionTitle(
                icon: Icons.reviews_outlined,
                title: adminText(context, ar: 'مراجعة التقييمات', en: 'Review moderation'),
                trailing: '${page.total}',
              ),
              if (page.items.isEmpty)
                AdminEmptyLine(text: adminText(context, ar: 'مفيش تقييمات هنا', en: 'No reviews here')),
              for (final r in page.items) ...[
                AdminCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      AdminChip(
                        label: '${r.integer('rating')}★',
                        tone: r.integer('rating') <= 2
                            ? AdminTone.danger
                            : (r.integer('rating') == 3 ? AdminTone.warning : AdminTone.success),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(r.str('targetName'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
                      ),
                      Text(adminAgo(context, r.date('createdAt')), style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                    ]),
                    const SizedBox(height: 6),
                    Text(r.str('comment', adminText(context, ar: '(من غير تعليق)', en: '(no comment)')),
                        style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
                    if (r.str('reply').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(adminText(context, ar: 'رد المتجر: ${r.str('reply')}', en: 'Store reply: ${r.str('reply')}'),
                          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    ],
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () => pushAdminPage(context,
                              AdminUserDetailsScreen(userId: r.integer('reviewerId'), initialName: r.str('reviewerName'))),
                          icon: const Icon(Icons.person_outline, size: 16),
                          label: Text(r.str('reviewerName'), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _delete(r),
                        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: Text(adminText(context, ar: 'حذف', en: 'Delete')),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 8),
              ],
            ];
          },
        ),
      ),
    ]);
  }
}
