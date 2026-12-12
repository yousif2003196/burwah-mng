import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';

/// PUSE — التجار والمحافظ (المرحلة 6، من السيرفر):
/// أرصدة المحافظ لكل نوع، السحوبات والشحنات المستنية، إعدادات السحب وحد الكاش مع المندوب،
/// وقايمة الحسابات بأرصدتها مع التجميد/فك التجميد وفتح البيانات الكاملة.
class PuseMerchantsScreen extends StatefulWidget {
  const PuseMerchantsScreen({super.key});

  @override
  State<PuseMerchantsScreen> createState() => _PuseMerchantsScreenState();
}

class _PuseMerchantsScreenState extends State<PuseMerchantsScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  static const _types = ['merchants', 'couriers', 'customers'];
  static const _statuses = ['all', 'active', 'frozen'];
  static const _sorts = ['balance', 'recent', 'newest'];
  int _type = 0;
  int _status = 0;
  int _sort = 0;
  String _q = '';

  late final _cubit = RemoteCubit<(PlatformJson, PlatformPage)>(
    () => loadBoth(
      _api.walletsSummary(),
      _api.wallets(type: _types[_type], status: _statuses[_status], sort: _sorts[_sort], q: _q),
    ),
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

  Future<void> _editSettings() async {
    final current = await _api.walletSettings();
    if (!mounted) return;
    final s = current.fold((f) {
      showAdminResult(context, (ok: false, message: f.message));
      return null;
    }, (v) => v);
    if (s == null) return;
    final values = await askPuseFields(
      context,
      title: adminText(context, ar: 'إعدادات المحافظ', en: 'Wallet settings'),
      confirm: adminText(context, ar: 'حفظ', en: 'Save'),
      note: adminText(context,
          ar: 'بتتطبق على كل التطبيق فورًا وبتتسجل في السجل الرقابي.',
          en: 'Applies app-wide immediately and is audited.'),
      fields: [
        puseField(adminText(context, ar: 'أقل مبلغ للسحب (ج.م)', en: 'Minimum withdrawal (EGP)'),
            initial: s.str('minWithdrawalAmount', '0'), number: true),
        puseField(adminText(context, ar: 'رسوم السحب الثابتة (ج.م)', en: 'Fixed withdrawal fee (EGP)'),
            initial: s.str('withdrawalFeeFixed', '0'), number: true),
        puseField(adminText(context, ar: 'أقصى كاش مع المندوب (ج.م)', en: 'Max cash held by a courier (EGP)'),
            initial: s.str('maxCashLimitForDelivery', '0'), number: true),
      ],
    );
    if (values == null || !mounted) return;
    final result = await _api.saveWalletSettings(
      minWithdrawal: num.tryParse(values[0]),
      withdrawalFee: num.tryParse(values[1]),
      courierCashCap: num.tryParse(values[2]),
    );
    if (mounted) showAdminResult(context, result);
  }

  Future<void> _open(PlatformJson row) async {
    final frozen = row.flag('frozen');
    final name = row.str('businessName', row.str('name', '#${row.integer('id')}'));
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            PuseInfoLine(adminText(context, ar: 'النوع', en: 'Type'), row.str('typeName')),
            PuseInfoLine(adminText(context, ar: 'الاسم', en: 'Name'), row.str('name')),
            PuseInfoLine(adminText(context, ar: 'السجل التجاري', en: 'CR number'), row.str('commercialRegister')),
            PuseInfoLine(adminText(context, ar: 'الموبايل', en: 'Phone'), row.str('phone')),
            PuseInfoLine(adminText(context, ar: 'الإيميل', en: 'Email'), row.str('email')),
            PuseInfoLine(adminText(context, ar: 'المحافظة', en: 'Governorate'), row.str('governorate')),
            PuseInfoLine(adminText(context, ar: 'الرصيد', en: 'Balance'), puseMoney(context, row.dbl('balance'))),
            PuseInfoLine(adminText(context, ar: 'سحب مستني', en: 'Pending withdrawal'),
                row.dbl('pendingWithdrawal') > 0 ? puseMoney(context, row.dbl('pendingWithdrawal')) : ''),
            PuseInfoLine(adminText(context, ar: 'آخر حركة', en: 'Last movement'), puseDate(row.date('lastMoveAt'))),
            const SizedBox(height: 12),
            AdminPrimaryButton(
              label: adminText(context, ar: 'بياناته الكاملة والتواصل', en: 'Full profile & contact'),
              onPressed: () {
                Navigator.pop(sheetContext);
                pushAdminPage(context, AdminUserDetailsScreen(userId: row.integer('id'), initialName: name));
              },
            ),
            const SizedBox(height: 8),
            AdminPrimaryButton(
              outlined: true,
              color: frozen ? AppColors.success : AppColors.danger,
              label: frozen
                  ? adminText(context, ar: 'فك تجميد الحساب', en: 'Unfreeze account')
                  : adminText(context, ar: 'تجميد الحساب', en: 'Freeze account'),
              onPressed: () async {
                Navigator.pop(sheetContext);
                await _toggleFreeze(row.integer('id'), frozen);
              },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _toggleFreeze(int id, bool frozen) async {
    if (frozen) {
      final ok = await confirmPuse(context,
          title: adminText(context, ar: 'فك التجميد', en: 'Unfreeze'),
          body: adminText(context, ar: 'الحساب هيرجع يدخل ويستخدم محفظته عادي.', en: 'The account can sign in and use its wallet again.'),
          confirm: adminText(context, ar: 'فك التجميد', en: 'Unfreeze'));
      if (!ok || !mounted) return;
      final result = await _api.unfreezeAccount(id);
      if (!mounted) return;
      showAdminResult(context, result);
      if (result.ok) _cubit.load();
      return;
    }
    final reason = await askAdminText(context,
        title: adminText(context, ar: 'تجميد الحساب', en: 'Freeze account'),
        hint: adminText(context, ar: 'السبب (بيتسجل في السجل الرقابي)', en: 'Reason (audited)'),
        body: adminText(context, ar: 'الحساب هيتقفل وجلساته هتخلص فورًا.', en: 'The account is locked and its sessions end now.'),
        confirm: adminText(context, ar: 'تجميد', en: 'Freeze'),
        minLength: 3,
        danger: true);
    if (reason == null || !mounted) return;
    final result = await _api.freezeAccount(id, reason);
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
              adminText(context, ar: 'التجار', en: 'Merchants'),
              adminText(context, ar: 'المناديب', en: 'Couriers'),
              adminText(context, ar: 'العملاء', en: 'Customers'),
            ],
            selected: _type,
            onSelected: (i) => _set(() => _type = i),
          ),
          const SizedBox(height: 8),
          AdminFilterBar(
            labels: [
              adminText(context, ar: 'الكل', en: 'All'),
              adminText(context, ar: 'شغالة', en: 'Active'),
              adminText(context, ar: 'مجمّدة', en: 'Frozen'),
            ],
            selected: _status,
            onSelected: (i) => _set(() => _status = i),
          ),
          const SizedBox(height: 8),
          AdminFilterBar(
            labels: [
              adminText(context, ar: 'الأعلى رصيدًا', en: 'Highest balance'),
              adminText(context, ar: 'آخر حركة', en: 'Recent activity'),
              adminText(context, ar: 'الأحدث', en: 'Newest'),
            ],
            selected: _sort,
            onSelected: (i) => _set(() => _sort = i),
          ),
          const SizedBox(height: 8),
          AdminSearchField(
            hint: adminText(context, ar: 'الاسم أو المتجر أو الموبايل أو السجل التجاري', en: 'Name, store, phone or CR'),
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
                  label: adminText(context, ar: 'أرصدة التجار', en: 'Merchant balances'),
                  value: puseMoney(context, s.dbl('merchantsBalance')),
                  note: adminText(context, ar: '${s.integer('merchants')} تاجر', en: '${s.integer('merchants')} merchants'),
                  color: AppColors.info,
                ),
                AdminStatCard(
                  icon: Icons.two_wheeler_outlined,
                  label: adminText(context, ar: 'أرصدة المناديب', en: 'Courier balances'),
                  value: puseMoney(context, s.dbl('couriersBalance')),
                  note: adminText(context, ar: '${s.integer('couriers')} مندوب', en: '${s.integer('couriers')} couriers'),
                  color: AppColors.purple,
                ),
                AdminStatCard(
                  icon: Icons.outbox_outlined,
                  label: adminText(context, ar: 'سحوبات مستنية', en: 'Pending withdrawals'),
                  value: '${s.integer('pendingWithdrawals')}',
                  note: puseMoney(context, s.dbl('pendingWithdrawalsAmount')),
                  color: AppColors.warning,
                ),
                AdminStatCard(
                  icon: Icons.ac_unit_rounded,
                  label: adminText(context, ar: 'حسابات مجمّدة', en: 'Frozen accounts'),
                  value: '${s.integer('frozen')}',
                  note: adminText(context,
                      ar: 'شحن مستني: ${s.integer('pendingTopUps')}', en: 'Pending top-ups: ${s.integer('pendingTopUps')}'),
                  color: AppColors.danger,
                ),
              ]),
              const SizedBox(height: 10),
              AdminListRow(
                icon: Icons.tune_rounded,
                color: AppColors.primaryDark,
                title: adminText(context, ar: 'إعدادات المحافظ', en: 'Wallet settings'),
                subtitle: adminText(context,
                    ar: 'أقل سحب، رسوم السحب، وأقصى كاش مع المندوب. قبول السحوبات من «القرارات ← المالية».',
                    en: 'Min withdrawal, fee and courier cash cap. Approve withdrawals from Decisions → Finance.'),
                onTap: _editSettings,
              ),
              const SizedBox(height: 12),
              AdminSectionTitle(
                icon: Icons.account_balance_wallet_outlined,
                title: adminText(context, ar: 'الحسابات والمحافظ', en: 'Accounts & wallets'),
                trailing: '${page.total}',
              ),
              if (page.items.isEmpty)
                AdminEmptyLine(text: adminText(context, ar: 'مفيش حسابات هنا', en: 'No accounts here'))
              else
                for (final r in page.items) ...[
                  AdminListRow(
                    icon: r.flag('frozen')
                        ? Icons.ac_unit_rounded
                        : (r.str('type') == 'courier' ? Icons.two_wheeler_outlined : Icons.storefront_outlined),
                    color: r.flag('frozen') ? AppColors.danger : AppColors.info,
                    title: r.str('businessName', r.str('name', '#${r.integer('id')}')),
                    subtitle: [
                      puseMoney(context, r.dbl('balance')),
                      if (r.dbl('pendingWithdrawal') > 0)
                        adminText(context,
                            ar: 'سحب مستني ${puseMoney(context, r.dbl('pendingWithdrawal'))}',
                            en: 'pending ${puseMoney(context, r.dbl('pendingWithdrawal'))}'),
                      r.str('phone'),
                      r.str('governorate'),
                    ].where((x) => x.isNotEmpty).join(' • '),
                    trailing: r.flag('frozen')
                        ? AdminChip(label: adminText(context, ar: 'مجمّد', en: 'Frozen'), tone: AdminTone.danger)
                        : null,
                    onTap: () => _open(r),
                  ),
                  const SizedBox(height: 8),
                ],
              if (page.total > page.items.length)
                AdminEmptyLine(
                    text: adminText(context,
                        ar: 'ظاهر أول ${page.items.length} من ${page.total}. استخدم البحث للباقي.',
                        en: 'Showing the first ${page.items.length} of ${page.total}. Use search for the rest.')),
            ];
          },
        ),
      ),
    ]);
  }
}
