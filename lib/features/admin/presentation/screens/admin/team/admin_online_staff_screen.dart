import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';

/// تاب «المتصلين» في «الفريق»: مين متصل دلوقتي ومين لأ من المدير التنفيذي ومديرين الحركة والمشرفين
/// (والمالية والدعم)، من `api/Admin/users/presence`. بيتحدّث لوحده كل 30 ثانية وهو ظاهر.
/// متصل = عنده جلسة شغالة والتطبيق مفتوح أو بعت حاجة للسيرفر في آخر 5 دقايق (أو عمل إجراء في آخر 15 دقيقة).
class AdminOnlineStaffScreen extends StatefulWidget {
  const AdminOnlineStaffScreen({super.key});

  @override
  State<AdminOnlineStaffScreen> createState() => _AdminOnlineStaffScreenState();
}

class _AdminOnlineStaffScreenState extends State<AdminOnlineStaffScreen> {
  final _api = AdminUsersApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<Map<String, dynamic>>(_api.presence)..load();
  Timer? _timer;

  /// all | executives | managers | supervisors | finance | support
  String _group = 'all';

  /// all | online | offline
  String _state = 'all';

  static const _groups = ['all', 'executives', 'managers', 'supervisors', 'finance', 'support'];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _cubit.load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cubit.close();
    super.dispose();
  }

  String _groupLabel(BuildContext context, String key) => switch (key) {
        'executives' => adminText(context, ar: 'المدير التنفيذي', en: 'Executives'),
        'managers' => adminText(context, ar: 'مديرين الحركة', en: 'Traffic managers'),
        'supervisors' => adminText(context, ar: 'المشرفين', en: 'Supervisors'),
        'finance' => adminText(context, ar: 'المالية', en: 'Finance'),
        'support' => adminText(context, ar: 'الدعم', en: 'Support'),
        _ => adminText(context, ar: 'الكل', en: 'All'),
      };

  IconData _groupIcon(String key) => switch (key) {
        'executives' => Icons.workspace_premium_outlined,
        'managers' => Icons.alt_route_outlined,
        'finance' => Icons.account_balance_wallet_outlined,
        'support' => Icons.headset_mic_outlined,
        _ => Icons.support_agent_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<Map<String, dynamic>>(
      cubit: _cubit,
      builder: (context, d) {
        final groups = d.obj('groups');
        final all = asJsonList(d['rows']);
        final rows = all
            .where((r) => _group == 'all' || r.str('group') == _group)
            .where((r) => _state == 'all' || (r.flag('online') == (_state == 'online')))
            .toList();
        final online = rows.where((r) => r.flag('online')).toList();
        final offline = rows.where((r) => !r.flag('online')).toList();
        int count(String key, String field) => key == 'all' ? d.integer(field) : groups.obj(key).integer(field);
        return [
          AdminStatGrid(cards: [
            AdminStatCard(
              icon: Icons.wifi_tethering,
              label: adminText(context, ar: 'متصل دلوقتي', en: 'Online now'),
              value: '${d.integer('online')}',
              color: AppColors.success,
              note: adminText(context, ar: 'من ${d.integer('total')}', en: 'of ${d.integer('total')}'),
            ),
            AdminStatCard(
              icon: Icons.alt_route_outlined,
              label: adminText(context, ar: 'مديرين الحركة', en: 'Traffic managers'),
              value: '${count('managers', 'online')}/${count('managers', 'total')}',
              color: AppColors.info,
            ),
            AdminStatCard(
              icon: Icons.support_agent_outlined,
              label: adminText(context, ar: 'المشرفين', en: 'Supervisors'),
              value: '${count('supervisors', 'online')}/${count('supervisors', 'total')}',
              color: AppColors.primaryDark,
              note: adminText(context,
                  ar: 'التنفيذي ${count('executives', 'online')}/${count('executives', 'total')}',
                  en: 'Exec ${count('executives', 'online')}/${count('executives', 'total')}'),
            ),
          ]),
          const SizedBox(height: 10),
          OpsChips(chips: [
            for (final g in _groups)
              if (g == 'all' || count(g, 'total') > 0)
                OpsChipData(
                  _groupLabel(context, g),
                  selected: _group == g,
                  count: count(g, 'total'),
                  onTap: () => setState(() => _group = g),
                ),
          ]),
          OpsChips(chips: [
            OpsChipData(adminText(context, ar: 'الكل', en: 'All'),
                selected: _state == 'all', onTap: () => setState(() => _state = 'all')),
            OpsChipData(adminText(context, ar: 'متصل', en: 'Online'),
                selected: _state == 'online', onTap: () => setState(() => _state = 'online')),
            OpsChipData(adminText(context, ar: 'غير متصل', en: 'Offline'),
                selected: _state == 'offline', onTap: () => setState(() => _state = 'offline')),
          ]),
          Text(
            adminText(context,
                ar: 'آخر تحديث ${adminAgo(context, d.date('checkedAt'))} · بيتحدّث لوحده كل 30 ثانية',
                en: 'Updated ${adminAgo(context, d.date('checkedAt'))} · refreshes every 30 s'),
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
          if (rows.isEmpty) AdminEmptyLine(text: adminText(context, ar: 'مفيش حد هنا', en: 'Nobody here')),
          if (online.isNotEmpty) ...[
            AdminSectionTitle(
              icon: Icons.circle,
              title: adminText(context, ar: 'متصل (${online.length})', en: 'Online (${online.length})'),
            ),
            for (final r in online) _row(context, r),
          ],
          if (offline.isNotEmpty) ...[
            AdminSectionTitle(
              icon: Icons.circle_outlined,
              title: adminText(context, ar: 'غير متصل (${offline.length})', en: 'Offline (${offline.length})'),
            ),
            for (final r in offline) _row(context, r),
          ],
        ];
      },
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> r) {
    final on = r.flag('online');
    final place = r.str('areasText').isNotEmpty
        ? supervisorAreasShort(r.str('areasText'))
        : [r.str('governorate'), r.str('city')].where((x) => x.isNotEmpty).join(' · ');
    final status = r.flag('frozen')
        ? adminText(context, ar: 'موقوف', en: 'Suspended')
        : on
            ? (r.flag('appOpen')
                ? adminText(context, ar: 'متصل · التطبيق مفتوح', en: 'Online · app open')
                : adminText(context, ar: 'متصل', en: 'Online'))
            : !r.flag('signedIn')
                ? adminText(context, ar: 'مسجّل خروج', en: 'Signed out')
                : r.date('lastSeenAt') == null
                    ? adminText(context, ar: 'ماظهرش من آخر تشغيل للسيرفر', en: 'Not seen since server start')
                    : adminText(context,
                        ar: 'آخر ظهور ${adminAgo(context, r.date('lastSeenAt'))}',
                        en: 'Last seen ${adminAgo(context, r.date('lastSeenAt'))}');
    final id = r.integer('id');
    final name = r.str('name', '#$id');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AdminListRow(
        icon: _groupIcon(r.str('group')),
        color: r.flag('frozen') ? AppColors.danger : (on ? AppColors.success : AppColors.textSecondary),
        title: name,
        subtitle: [r.str('roleAr'), place, status].where((x) => x.isNotEmpty).join(' • '),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? AppColors.success : AppColors.textSecondary.withValues(alpha: 0.4),
            ),
          ),
          IconButton(
            tooltip: adminText(context, ar: 'محادثة', en: 'Chat'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.forum_outlined, size: 20, color: AppColors.info),
            onPressed: () => openDirectChat(
              context,
              userId: id,
              title: name,
              subtitle: r.str('roleAr'),
            ),
          ),
        ]),
        onTap: () => pushPage<void>(context, AdminUserDetailsScreen(userId: id, initialName: name)),
      ),
    );
  }
}
