import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';

/// الحسابات الداخلية بالدور من السيرفر (`api/Admin/users?type=executives|managers|finance|support`):
/// الاسم والإيميل والتليفون والحالة، وكل واحد بيفتح بياناته الكاملة والتواصل معاه (إشعار / محادثة / اتصال).
class AdminStaffListScreen extends StatefulWidget {
  const AdminStaffListScreen({super.key, this.initialType = 'executives', this.onManageAccounts});

  final String initialType;

  /// شاشة إدارة المديرين التنفيذيين (`AdminExecutivesScreen` من السيرفر، المرحلة 6).
  final VoidCallback? onManageAccounts;

  @override
  State<AdminStaffListScreen> createState() => _AdminStaffListScreenState();
}

class _AdminStaffListScreenState extends State<AdminStaffListScreen> {
  static const _types = ['executives', 'managers', 'finance', 'support'];
  final _api = AdminUsersApi(sl<OpsApi>());
  late String _type = widget.initialType;
  int _status = 0;
  String _q = '';

  static const _statuses = ['all', 'active', 'frozen'];

  late final _cubit = RemoteCubit<AdminUsersPage>(
      () => _api.list(q: _q, type: _type, status: _statuses[_status], sort: 'name', pageSize: 100))
    ..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set(VoidCallback change) {
    setState(change);
    _cubit.load();
  }

  String _label(BuildContext context, String t) => switch (t) {
        'executives' => adminText(context, ar: 'المديرين التنفيذيين', en: 'Executives'),
        'managers' => adminText(context, ar: 'مديرين الحركة', en: 'Traffic managers'),
        'finance' => adminText(context, ar: 'الماليات', en: 'Finance'),
        _ => adminText(context, ar: 'الدعم', en: 'Support'),
      };

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(children: [
          AdminFilterBar(
            labels: [for (final t in _types) _label(context, t)],
            selected: _types.indexOf(_type),
            onSelected: (i) => _set(() => _type = _types[i]),
          ),
          const SizedBox(height: 8),
          AdminFilterBar(
            labels: [
              adminText(context, ar: 'الكل', en: 'All'),
              adminText(context, ar: 'شغالين', en: 'Active'),
              adminText(context, ar: 'موقوفين', en: 'Suspended'),
            ],
            selected: _status,
            onSelected: (i) => _set(() => _status = i),
          ),
          const SizedBox(height: 8),
          AdminSearchField(
            hint: adminText(context, ar: 'دوّر بالاسم أو الإيميل أو الموبايل', en: 'Search by name, email or phone'),
            onChanged: (v) {
              _q = v;
              _cubit.load();
            },
          ),
        ]),
      ),
      Expanded(
        child: AdminRemoteView<AdminUsersPage>(
          cubit: _cubit,
          builder: (context, page) => [
            if (_type == 'executives' && widget.onManageAccounts != null) ...[
              AdminListRow(
                icon: Icons.manage_accounts_outlined,
                color: AppColors.warning,
                title: adminText(context, ar: 'إضافة وتعديل وإيقاف المديرين التنفيذيين', en: 'Add, edit and suspend executives'),
                subtitle: adminText(context,
                    ar: 'من السيرفر: إضافة، تعديل، إيقاف، كلمة سر، جلسات، حذف، وسجل النشاط',
                    en: 'Server-backed: add, edit, suspend, password, sessions, delete and activity'),
                onTap: widget.onManageAccounts,
              ),
              const SizedBox(height: 10),
            ],
            AdminSectionTitle(
              icon: Icons.badge_outlined,
              title: _label(context, _type),
              trailing: '${page.total}',
            ),
            if (page.items.isEmpty)
              AdminEmptyLine(text: adminText(context, ar: 'مفيش حسابات هنا', en: 'No accounts here'))
            else
              for (final u in page.items) ...[
                AdminListRow(
                  icon: Icons.person_outline,
                  color: u.frozen ? AppColors.danger : AppColors.info,
                  title: u.displayName,
                  subtitle: [u.email, u.phone, u.governorate].where((x) => x.isNotEmpty).join(' • '),
                  trailing: u.frozen
                      ? AdminChip(label: adminText(context, ar: 'موقوف', en: 'Suspended'), tone: AdminTone.danger)
                      : null,
                  onTap: () => pushAdminPage(context, AdminUserDetailsScreen(userId: u.id, initialName: u.displayName)),
                ),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    ]);
  }
}
