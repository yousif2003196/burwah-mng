import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_coupons_api.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_coupon_form_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

String _money(num v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// «45% (حد 50 ج.م)» or «30 ج.م».
String couponValueText(BuildContext context, PlatformJson c) {
  final fixed = c.str('discountType') == 'fixed';
  final cap = c.dbl('maxDiscount');
  if (fixed) return adminText(context, ar: '${_money(c.dbl('value'))} ج.م', en: 'EGP ${_money(c.dbl('value'))}');
  final base = '${_money(c.dbl('value'))}%';
  return cap > 0 ? adminText(context, ar: '$base (حد ${_money(cap)} ج.م)', en: '$base (max EGP ${_money(cap)})') : base;
}

AdminTone _stateTone(String state) => switch (state) {
      'active' => AdminTone.success,
      'scheduled' => AdminTone.info,
      'paused' => AdminTone.neutral,
      _ => AdminTone.warning,
    };

/// Discount coupons: totals given (and who paid them), the list with state and
/// uses, create / edit / pause, and each coupon's orders.
class PuseCouponsScreen extends StatefulWidget {
  const PuseCouponsScreen({super.key});

  @override
  State<PuseCouponsScreen> createState() => _PuseCouponsScreenState();
}

class _PuseCouponsScreenState extends State<PuseCouponsScreen> {
  final _api = AdminCouponsApi(sl<OpsApi>());
  static const _statuses = ['active', 'ended', 'all'];
  int _status = 0;
  String _q = '';

  late final _cubit = RemoteCubit<(PlatformJson, List<PlatformJson>)>(
    () => loadBoth(_api.summary(), _api.coupons(status: _statuses[_status], q: _q)),
  )..load();

  @override
  void initState() {
    super.initState();
    FinanceGateRefs.refresh();
  }

  Future<void> _reload() async {
    await FinanceGateRefs.refresh();
    await _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _openForm([PlatformJson? coupon]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PuseCouponFormScreen(coupon: coupon)),
    );
    if (saved == true) _reload();
  }

  Future<void> _toggle(PlatformJson c) async {
    final result = await _api.setActive(c.integer('id'), !c.flag('isActive'));
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'كوبونات الخصم', en: 'Discount coupons')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: Text(adminText(context, ar: 'كوبون جديد', en: 'New coupon')),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(children: [
            AdminFilterBar(
              labels: [
                adminText(context, ar: 'الشغالة', en: 'Active'),
                adminText(context, ar: 'المنتهية والموقوفة', en: 'Ended & paused'),
                adminText(context, ar: 'الكل', en: 'All'),
              ],
              selected: _status,
              onSelected: (i) {
                setState(() => _status = i);
                _cubit.load();
              },
            ),
            const SizedBox(height: 8),
            AdminSearchField(
              hint: adminText(context, ar: 'الكود أو الاسم', en: 'Code or title'),
              onChanged: (v) {
                _q = v;
                _cubit.load();
              },
            ),
          ]),
        ),
        Expanded(
          child: AdminRemoteView<(PlatformJson, List<PlatformJson>)>(
            cubit: _cubit,
            builder: (context, data) {
              final (summary, coupons) = data;
              final c = summary.obj('coupons');
              return [
                // Changes waiting for the other side's approval (admin ↔ finance supervisor).
                FinanceGatePendingBanner(
                  paths: AdminCouponsApi.gatePaths(coupons.map((x) => x.integer('id'))),
                  onChanged: _reload,
                ),
                OpsLikeNote(
                  text: adminText(context,
                      ar: 'أي كوبون جديد أو تعديل أو إيقاف بيتبعت للموافقة: من الأدمن للمشرف المالي، ومن المشرف المالي للأدمن.',
                      en: 'Every new coupon, edit or pause goes for approval: admin ↔ finance supervisor.'),
                ),
                AdminStatGrid(cards: [
                  AdminStatCard(
                    icon: Icons.account_balance_outlined,
                    label: adminText(context, ar: 'على حساب التطبيق', en: 'Paid by the app'),
                    value: '${_money(c.obj('platform').dbl('amount'))} ج.م',
                    note: adminText(context,
                        ar: '${c.obj('platform').integer('orders')} طلب · آخر 30 يوم',
                        en: '${c.obj('platform').integer('orders')} orders · 30 days'),
                    color: AppColors.info,
                  ),
                  AdminStatCard(
                    icon: Icons.storefront_outlined,
                    label: adminText(context, ar: 'على حساب التجار', en: 'Paid by merchants'),
                    value: '${_money(c.obj('merchant').dbl('amount'))} ج.م',
                    note: adminText(context,
                        ar: '${c.obj('merchant').integer('orders')} طلب · آخر 30 يوم',
                        en: '${c.obj('merchant').integer('orders')} orders · 30 days'),
                    color: AppColors.purple,
                  ),
                ]),
                const SizedBox(height: 12),
                AdminSectionTitle(
                  icon: Icons.confirmation_number_outlined,
                  title: adminText(context, ar: 'الكوبونات', en: 'Coupons'),
                  trailing: '${coupons.length}',
                ),
                if (coupons.isEmpty)
                  AdminEmptyLine(text: adminText(context, ar: 'مفيش كوبونات هنا', en: 'No coupons here')),
                for (final coupon in coupons) ...[
                  _CouponCard(
                    coupon: coupon,
                    onOpen: () => pushAdminPage(context, _CouponDetailsScreen(id: coupon.integer('id'), onEdit: _openForm)),
                    onEdit: () => _openForm(coupon),
                    onToggle: () => _toggle(coupon),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 70),
              ];
            },
          ),
        ),
      ]),
    );
  }
}

class _CouponCard extends StatelessWidget {
  const _CouponCard({required this.coupon, required this.onOpen, required this.onEdit, required this.onToggle});

  final PlatformJson coupon;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = coupon;
    final scope = [
      if (c.str('merchantName').isNotEmpty) c.str('merchantName'),
      if (c.str('categoryName').isNotEmpty) c.str('categoryName'),
    ];
    final uses = c.integer('uses');
    final maxUses = c.intOrNull('maxUses');
    return AdminCard(
      onTap: onOpen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.infoLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.info.withValues(alpha: 0.35)),
            ),
            child: Text(c.str('code'),
                textDirection: TextDirection.ltr,
                style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1, color: AppColors.infoDark)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(couponValueText(context, c),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.ink)),
          ),
          AdminChip(label: c.str('stateAr'), tone: _stateTone(c.str('state'))),
        ]),
        if (c.str('title').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(c.str('title'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, children: [
          AdminChip(
            label: c.str('fundedBy') == 'merchant'
                ? adminText(context, ar: 'على حساب التاجر', en: 'Merchant pays')
                : adminText(context, ar: 'على حساب التطبيق', en: 'App pays'),
            tone: c.str('fundedBy') == 'merchant' ? AdminTone.warning : AdminTone.info,
          ),
          if (scope.isNotEmpty) AdminChip(label: scope.join(' · '), tone: AdminTone.neutral),
          if (c.dbl('minOrder') > 0)
            AdminChip(label: adminText(context, ar: 'أقل طلب ${_money(c.dbl('minOrder'))}', en: 'Min ${_money(c.dbl('minOrder'))}'), tone: AdminTone.neutral),
        ]),
        const SizedBox(height: 6),
        Text(
          adminText(context,
              ar: 'اتستخدم $uses${maxUses == null ? '' : ' من $maxUses'} مرة · خصم ${_money(c.dbl('totalDiscount'))} ج.م'
                  '${c.date('endsAt') == null ? '' : ' · لحد ${puseDate(c.date('endsAt'))}'}',
              en: 'Used $uses${maxUses == null ? '' : ' of $maxUses'} · EGP ${_money(c.dbl('totalDiscount'))} off'
                  '${c.date('endsAt') == null ? '' : ' · until ${puseDate(c.date('endsAt'))}'}'),
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: Text(adminText(context, ar: 'تعديل', en: 'Edit')),
          ),
          TextButton.icon(
            onPressed: onToggle,
            style: TextButton.styleFrom(foregroundColor: c.flag('isActive') ? AppColors.danger : AppColors.successDark),
            icon: Icon(c.flag('isActive') ? Icons.pause_circle_outline : Icons.play_circle_outline, size: 16),
            label: Text(c.flag('isActive')
                ? adminText(context, ar: 'إيقاف', en: 'Pause')
                : adminText(context, ar: 'تشغيل', en: 'Resume')),
          ),
        ]),
      ]),
    );
  }
}

/// A coupon with the orders that used it.
class _CouponDetailsScreen extends StatefulWidget {
  const _CouponDetailsScreen({required this.id, required this.onEdit});

  final int id;
  final Future<void> Function([PlatformJson? coupon]) onEdit;

  @override
  State<_CouponDetailsScreen> createState() => _CouponDetailsScreenState();
}

class _CouponDetailsScreenState extends State<_CouponDetailsScreen> {
  final _api = AdminCouponsApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<PlatformJson>(() => _api.coupon(widget.id))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'تفاصيل الكوبون', en: 'Coupon details')),
      body: AdminRemoteView<PlatformJson>(
        cubit: _cubit,
        builder: (context, d) {
          final c = d.obj('coupon');
          final orders = asJsonList(d['orders']);
          return [
            _CouponCard(
              coupon: c,
              onOpen: () {},
              onEdit: () async {
                await widget.onEdit(c);
                _cubit.load();
              },
              onToggle: () async {
                final result = await _api.setActive(c.integer('id'), !c.flag('isActive'));
                if (!context.mounted) return;
                showAdminResult(context, result);
                if (result.ok) _cubit.load();
              },
            ),
            const SizedBox(height: 12),
            AdminSectionTitle(
              icon: Icons.receipt_long_outlined,
              title: adminText(context, ar: 'الطلبات اللي استخدمته', en: 'Orders that used it'),
              trailing: '${orders.length}',
            ),
            if (orders.isEmpty) AdminEmptyLine(text: adminText(context, ar: 'لسه محدش استخدمه', en: 'Not used yet')),
            for (final o in orders) ...[
              AdminCard(
                onTap: () => pushAdminPage(context,
                    AdminUserDetailsScreen(userId: o.integer('customerId'), initialName: o.str('customer'))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('#${o.integer('id')} · ${o.str('customer')}',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
                      Text(puseDate(o.date('createdAt')), style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(adminText(context, ar: 'خصم ${_money(o.dbl('discount'))} ج.م', en: 'EGP ${_money(o.dbl('discount'))} off'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.successDark)),
                    if (o.flag('cancelled'))
                      AdminChip(label: adminText(context, ar: 'اتلغى (المرة رجعت)', en: 'Cancelled (use returned)'), tone: AdminTone.neutral),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
            ],
          ];
        },
      ),
    );
  }
}

/// A small info line (blue) above the list.
class OpsLikeNote extends StatelessWidget {
  const OpsLikeNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.verified_user_outlined, size: 16, color: AppColors.info),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary))),
        ]),
      );
}
