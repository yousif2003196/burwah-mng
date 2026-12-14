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
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

/// Frozen accounts (customers, merchants, couriers): who froze each one, when
/// and why (from the server's audit log), with unfreeze.
class PuseFrozenAccountsScreen extends StatefulWidget {
  const PuseFrozenAccountsScreen({super.key});

  @override
  State<PuseFrozenAccountsScreen> createState() => _PuseFrozenAccountsScreenState();
}

class _PuseFrozenAccountsScreenState extends State<PuseFrozenAccountsScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  static const _types = ['all', 'customers', 'merchants', 'couriers'];
  int _type = 0;
  String _q = '';

  late final _cubit = RemoteCubit<PlatformPage>(() => _api.frozenAccounts(type: _types[_type], q: _q))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _unfreeze(PlatformJson a) async {
    final ok = await confirmPuse(context,
        title: adminText(context, ar: 'فك تجميد ${a.str('name')}', en: 'Unfreeze ${a.str('name')}'),
        body: adminText(context, ar: 'الحساب هيرجع يشتغل وصاحبه هيوصله إشعار.', en: 'The account works again and the owner is notified.'),
        confirm: adminText(context, ar: 'فك التجميد', en: 'Unfreeze'));
    if (!ok || !mounted) return;
    final result = await _api.unfreezeAccount(a.integer('id'));
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'الحسابات المجمّدة', en: 'Frozen accounts')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(children: [
            AdminFilterBar(
              labels: [
                adminText(context, ar: 'الكل', en: 'All'),
                adminText(context, ar: 'العملاء', en: 'Customers'),
                adminText(context, ar: 'التجار', en: 'Merchants'),
                adminText(context, ar: 'المناديب', en: 'Couriers'),
              ],
              selected: _type,
              onSelected: (i) {
                setState(() => _type = i);
                _cubit.load();
              },
            ),
            const SizedBox(height: 8),
            AdminSearchField(
              hint: adminText(context, ar: 'الاسم أو الموبايل أو الإيميل أو رقم الحساب', en: 'Name, phone, email or ID'),
              onChanged: (v) {
                _q = v;
                _cubit.load();
              },
            ),
          ]),
        ),
        Expanded(
          child: AdminRemoteView<PlatformPage>(
            cubit: _cubit,
            builder: (context, page) => [
              AdminSectionTitle(
                icon: Icons.ac_unit_rounded,
                title: adminText(context, ar: 'المجمّدين', en: 'Frozen'),
                trailing: '${page.total}',
              ),
              if (page.items.isEmpty)
                AdminEmptyLine(text: adminText(context, ar: 'مفيش حسابات مجمّدة', en: 'No frozen accounts')),
              for (final a in page.items) ...[
                _FrozenCard(account: a, onUnfreeze: () => _unfreeze(a)),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

class _FrozenCard extends StatelessWidget {
  const _FrozenCard({required this.account, required this.onUnfreeze});

  final PlatformJson account;
  final VoidCallback onUnfreeze;

  @override
  Widget build(BuildContext context) {
    final a = account;
    final title = a.str('businessName').isNotEmpty ? '${a.str('businessName')} · ${a.str('name')}' : a.str('name');
    final by = a.str('frozenBy');
    final reason = a.str('reason');
    final at = a.date('frozenAt');
    return AdminCard(
      onTap: () => pushAdminPage(context, AdminUserDetailsScreen(userId: a.integer('id'), initialName: a.str('name'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.ink)),
          ),
          AdminChip(label: a.str('typeName'), tone: AdminTone.info),
        ]),
        const SizedBox(height: 4),
        Text([a.str('phone'), a.str('governorate')].where((s) => s.isNotEmpty).join(' · '),
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
        const Divider(height: 16),
        _line(context, Icons.person_off_outlined, adminText(context, ar: 'جمّده', en: 'Frozen by'),
            by.isNotEmpty ? by : adminText(context, ar: 'غير مسجّل (تجميد قديم)', en: 'Not recorded (old freeze)')),
        if (at != null) _line(context, Icons.schedule, adminText(context, ar: 'إمتى', en: 'When'), puseDate(at)),
        _line(context, Icons.notes_rounded, adminText(context, ar: 'السبب', en: 'Reason'),
            reason.isNotEmpty ? reason : adminText(context, ar: 'من غير سبب مسجّل', en: 'No reason recorded')),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: onUnfreeze,
            icon: const Icon(Icons.lock_open_rounded, size: 16),
            label: Text(adminText(context, ar: 'فك التجميد', en: 'Unfreeze')),
          ),
        ),
      ]),
    );
  }

  Widget _line(BuildContext context, IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 15, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Text('$label: ', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Expanded(child: Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.ink))),
        ]),
      );
}
