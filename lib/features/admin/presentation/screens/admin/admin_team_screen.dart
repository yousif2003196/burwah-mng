import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/supervisor_areas_view.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/admin_broadcast_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/team/admin_executives_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/team/admin_online_staff_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/team/admin_staff_list_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/team/admin_traffic_managers_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_platform_hubs.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/auth/domain/entities/app_section.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_supervisor_supervisors_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_tm_decisions_review_screen.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_pending_work_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart' show tmApi;

/// تاب «الفريق» (نقط 6 و7 و9): الحسابات الداخلية وشغلها، كله من السيرفر ومن غير نطاق.
/// 0 = المشرفين والمتابعة والتواصل، 1 = مديرين الحركة وتقاريرهم، 2 = الحسابات (تنفيذيين / مديرين حركة / ماليات / دعم)،
/// 3 = المتصلين (مين متصل ومين لأ).
class AdminTeamScreen extends StatefulWidget {
  /// يفتح قسم مشرف "بصلاحية المشرف" (زي قسم مدير الحركة).
  const AdminTeamScreen({super.key});

  @override
  State<AdminTeamScreen> createState() => _AdminTeamScreenState();
}

class _AdminTeamScreenState extends State<AdminTeamScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.scaffold,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AdminSegmentedTabs(
              labels: [
                adminText(context, ar: 'المشرفين', en: 'Supervisors'),
                adminText(context, ar: 'مديرين الحركة', en: 'Traffic managers'),
                adminText(context, ar: 'الحسابات', en: 'Accounts'),
                adminText(context, ar: 'المتصلين', en: 'Online'),
              ],
              icons: const [
                Icons.support_agent_outlined,
                Icons.alt_route_outlined,
                Icons.manage_accounts_outlined,
                Icons.wifi_tethering,
              ],
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                const _TeamSupervisors(),
                const AdminTrafficManagersScreen(),
                AdminStaffListScreen(
                  onManageAccounts: () => pushAdminSubPage(
                    context,
                    (ar: 'المديرين التنفيذيين', en: 'Executives'),
                    const AdminExecutivesScreen(),
                  ),
                ),
                // بيتبني أول ما التاب يتفتح بس (علشان التحديث كل 30 ثانية ميشتغلش من غير لازمة).
                if (_tab == 3) const AdminOnlineStaffScreen() else const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// المشرفين: أرقام الشغل المتعلّق (من `api/TrafficManager/pending-work` اللي بقى يرجّع كل المشرفين للأدمن)،
/// والتقارير، وإدارة الحسابات، والتوجيهات والتواصل.
class _TeamSupervisors extends StatefulWidget {
  const _TeamSupervisors();

  @override
  State<_TeamSupervisors> createState() => _TeamSupervisorsState();
}

class _TeamSupervisorsState extends State<_TeamSupervisors> {
  late final _cubit = RemoteCubit<Json>(() => tmApi.pendingWork())..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (trafficIcon, trafficTitle, trafficHint) = adminSectionInfo(context, AppSection.traffic);
    return AdminRemoteView<Json>(
      cubit: _cubit,
      builder: (context, d) {
        final sups = asJsonList(d['supervisors']);
        final late = sups.fold<int>(0, (s, r) => s + r.integer('over24h'));
        final withLate = sups.where((r) => r.integer('over24h') > 0).length;
        final suspended = sups.where((r) => r.flag('suspended')).length;
        final top = sups.where((r) => r.integer('pending') > 0).take(5).toList();
        return [
          AdminStatGrid(cards: [
            AdminStatCard(
              icon: Icons.groups_outlined,
              label: adminText(context, ar: 'المشرفين', en: 'Supervisors'),
              value: '${sups.length}',
              note: adminText(context, ar: 'موقوف: $suspended', en: 'Suspended: $suspended'),
            ),
            AdminStatCard(
              icon: Icons.hourglass_top_rounded,
              label: adminText(context, ar: 'متعلّق عندهم', en: 'Waiting at them'),
              value: '${d.integer('total')}',
              color: AppColors.warning,
            ),
            AdminStatCard(
              icon: Icons.timer_off_outlined,
              label: adminText(context, ar: 'متأخر (+24 ساعة)', en: 'Late (24h+)'),
              value: '$late',
              color: AppColors.danger,
              note: adminText(context, ar: 'عند $withLate مشرف', en: 'At $withLate supervisors'),
            ),
          ]),
          if (top.isNotEmpty) ...[
            AdminSectionTitle(
              icon: Icons.local_fire_department_outlined,
              title: adminText(context, ar: 'أكتر واقف عندهم', en: 'Most waiting'),
            ),
            for (final s in top) ...[
              AdminListRow(
                icon: Icons.person_outline,
                color: s.integer('over24h') > 0 ? AppColors.danger : AppColors.warning,
                title: s.str('name'),
                subtitle: [
                  s.str('typeAr'),
                  s.str('areasText').isNotEmpty ? supervisorAreasShort(s.str('areasText')) : s.str('governorate'),
                  adminText(context, ar: 'متعلّق ${s.integer('pending')}', en: '${s.integer('pending')} waiting'),
                  if (s.integer('over24h') > 0)
                    adminText(context, ar: 'متأخر ${s.integer('over24h')}', en: '${s.integer('over24h')} late'),
                ].where((x) => x.isNotEmpty).join(' • '),
                onTap: () async {
                  await pushAdminPage(context, const TmPendingWorkScreen());
                  _cubit.load();
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
          AdminSectionTitle(icon: Icons.assessment_outlined, title: adminText(context, ar: 'التقارير', en: 'Reports')),
          AdminListRow(
            icon: Icons.hourglass_top_rounded,
            color: AppColors.warning,
            title: adminText(context, ar: 'شغل كل المشرفين', en: "All supervisors' work"),
            subtitle: adminText(context,
                ar: 'كل مشرف: واقف عنده إيه، أقدم واحدة، المتأخر، وتقريره (المقبول / المعلّق / المرفوض / المحذوف)',
                en: 'Per supervisor: what waits, the oldest, the late, and his report (approved / held / rejected / deleted)'),
            onTap: () async {
              await pushAdminPage(context, const TmPendingWorkScreen());
              _cubit.load();
            },
          ),
          const SizedBox(height: 8),
          AdminListRow(
            icon: Icons.rule_folder_outlined,
            color: AppColors.info,
            title: adminText(context, ar: 'مراجعة قرارات مديرين الحركة', en: "Traffic managers' decisions"),
            subtitle: adminText(context,
                ar: 'القرارات اللي غيّروا فيها قرار المشرف، مع إمكانية إلغاء القرار',
                en: "Decisions that changed a supervisor's call, with reversal"),
            onTap: () => pushAdminPage(context, const HeadTmDecisionsReviewScreen()),
          ),
          AdminSectionTitle(icon: Icons.manage_accounts_outlined, title: adminText(context, ar: 'الإدارة', en: 'Management')),
          AdminListRow(
            icon: Icons.admin_panel_settings_outlined,
            color: AppColors.primaryDark,
            title: adminText(context, ar: 'حسابات المشرفين ومديرين الحركة', en: 'Supervisor & manager accounts'),
            subtitle: adminText(context,
                ar: 'إضافة، صلاحيات، إيقاف، كلمة سر، إنهاء الجلسات، نقل لمدير حركة، حذف، وسجل النشاط',
                en: 'Add, permissions, suspend, password, end sessions, transfer, delete, and activity log'),
            onTap: () => pushAdminSubPage(
              context,
              (ar: 'حسابات المشرفين', en: 'Supervisor accounts'),
              const HeadSupervisorSupervisorsScreen(),
            ),
          ),
          const SizedBox(height: 8),
          AdminListRow(
            icon: trafficIcon,
            color: AppColors.info,
            title: trafficTitle,
            subtitle: trafficHint,
            onTap: () => AdminPlatformHub.push(context, adminTrafficHub()),
          ),
          AdminSectionTitle(icon: Icons.forum_outlined, title: adminText(context, ar: 'التوجيهات والتواصل', en: 'Directives & contact')),
          AdminListRow(
            icon: Icons.campaign_outlined,
            color: AppColors.warning,
            title: adminText(context, ar: 'التوجيهات والبث', en: 'Directives & broadcast'),
            subtitle: adminText(context,
                ar: 'توجيه لكل المشرفين أو نوع معيّن أو مديرين الحركة أو التنفيذيين أو حساب واحد',
                en: 'A directive to all supervisors, one type, the managers, the executives or one account'),
            onTap: () => pushAdminPage(context, const AdminBroadcastScreen()),
          ),
          const SizedBox(height: 8),
          AdminListRow(
            icon: Icons.chat_bubble_outline,
            color: AppColors.success,
            title: adminText(context, ar: 'الدردشة المباشرة', en: 'Direct chat'),
            subtitle: adminText(context,
                ar: 'محادثاتك مع المشرفين والمديرين. لمحادثة جديدة افتح الحساب من «الحسابات»',
                en: 'Your chats with the team. For a new one open the account from "Accounts"'),
            trailing: AccountChatUnreadBadge(
              accountId: 'admin',
              child: MotionIcon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
            ),
            onTap: () => pushAdminPage(context, const AccountConversationsScreen(accountId: 'admin')),
          ),
        ];
      },
    );
  }
}
