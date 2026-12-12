import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_ops_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/head_manager_follow_screen.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_pending_work_screen.dart';

/// مديرين الحركة (نقطة 6): القايمة من `api/BossOfSupervisor/traffic-managers` (كل المديرين، من غير نطاق).
class AdminTrafficManagersScreen extends StatefulWidget {
  const AdminTrafficManagersScreen({super.key});

  @override
  State<AdminTrafficManagersScreen> createState() => _AdminTrafficManagersScreenState();
}

class _AdminTrafficManagersScreenState extends State<AdminTrafficManagersScreen> {
  final _api = AdminOpsApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<List<AdminJson>>(_api.trafficManagers)..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<List<AdminJson>>(
      cubit: _cubit,
      builder: (context, rows) {
        final online = rows.where((r) => r.flag('isOnline')).length;
        final frozen = rows.where((r) => r.flag('isFrozen')).length;
        final sups = rows.fold<int>(0, (s, r) => s + r.integer('supervisorsCount'));
        final decisions = rows.fold<int>(0, (s, r) => s + r.integer('decisionsLast30Days'));
        return [
          AdminStatGrid(cards: [
            AdminStatCard(
              icon: Icons.alt_route_outlined,
              label: adminText(context, ar: 'مديرين الحركة', en: 'Traffic managers'),
              value: '${rows.length}',
              note: adminText(context, ar: 'متصل: $online • موقوف: $frozen', en: 'Online: $online • Suspended: $frozen'),
            ),
            AdminStatCard(
              icon: Icons.groups_outlined,
              label: adminText(context, ar: 'مشرفينهم', en: 'Their supervisors'),
              value: '$sups',
              color: AppColors.success,
            ),
            AdminStatCard(
              icon: Icons.fact_check_outlined,
              label: adminText(context, ar: 'قرارات آخر 30 يوم', en: 'Decisions (30 days)'),
              value: '$decisions',
              color: AppColors.warning,
            ),
          ]),
          AdminSectionTitle(
            icon: Icons.alt_route_outlined,
            title: adminText(context, ar: 'القايمة', en: 'List'),
            trailing: '${rows.length}',
          ),
          if (rows.isEmpty)
            AdminEmptyLine(text: adminText(context, ar: 'مفيش مديرين حركة', en: 'No traffic managers'))
          else
            for (final r in rows) ...[
              _ManagerCard(
                row: r,
                onTap: () async {
                  await pushAdminPage(context, AdminTrafficManagerPage(row: r, api: _api));
                  _cubit.load();
                },
              ),
              const SizedBox(height: 10),
            ],
        ];
      },
    );
  }
}

class _ManagerCard extends StatelessWidget {
  const _ManagerCard({required this.row, required this.onTap});

  final AdminJson row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final area = [row.str('kindAr'), row.str('managerAreas', row.str('governorate'))].where((x) => x.isNotEmpty).join(' • ');
    return AdminCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.circle, size: 9, color: row.flag('isOnline') ? AppColors.success : AppColors.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(row.str('name', '#${row.integer('id')}'),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
          ),
          if (row.flag('isFrozen'))
            AdminChip(label: adminText(context, ar: 'موقوف', en: 'Suspended'), tone: AdminTone.danger),
        ]),
        if (area.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(area, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          AdminChip(
              label: adminText(context, ar: 'مشرفين ${row.integer('supervisorsCount')}', en: '${row.integer('supervisorsCount')} supervisors'),
              tone: AdminTone.info),
          AdminChip(
              label: adminText(context, ar: 'متصل ${row.integer('onlineSupervisors')}', en: '${row.integer('onlineSupervisors')} online'),
              tone: AdminTone.success),
          if (row.integer('suspendedSupervisors') > 0)
            AdminChip(
                label: adminText(context, ar: 'موقوف ${row.integer('suspendedSupervisors')}', en: '${row.integer('suspendedSupervisors')} suspended'),
                tone: AdminTone.danger),
          if (row.integer('undistributedCount') > 0)
            AdminChip(
                label: adminText(context, ar: 'مش متوزع ${row.integer('undistributedCount')}', en: '${row.integer('undistributedCount')} undistributed'),
                tone: AdminTone.warning),
          AdminChip(
              label: adminText(context, ar: 'قرارات 30 يوم: ${row.integer('decisionsLast30Days')}', en: '30-day decisions: ${row.integer('decisionsLast30Days')}')),
        ]),
        const SizedBox(height: 6),
        Text(
          adminText(context, ar: 'آخر نشاط: ${adminAgo(context, row.date('lastActivityAt'))}', en: 'Last active: ${adminAgo(context, row.date('lastActivityAt'))}'),
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
      ]),
    );
  }
}

/// صفحة مدير حركة واحد: تقرير قراراته (المنفذ / المرفوض / التحويل / ...) والمتعلّق عند مشرفينه،
/// والإجراءات: متابعة لحظية وملفه (إيقاف، كلمة سر، حذف)، والتواصل (إشعار، محادثة، اتصال).
class AdminTrafficManagerPage extends StatefulWidget {
  const AdminTrafficManagerPage({super.key, required this.row, required this.api});

  final AdminJson row;
  final AdminOpsApi api;

  @override
  State<AdminTrafficManagerPage> createState() => _AdminTrafficManagerPageState();
}

class _AdminTrafficManagerPageState extends State<AdminTrafficManagerPage> {
  static const _dayOptions = [7, 30, 90];
  int _days = 30;
  String _group = 'all';
  int get _id => widget.row.integer('id');
  late final _cubit = RemoteCubit<AdminJson>(_load)..load();

  Future<Either<Failure, AdminJson>> _load() => widget.api.managerDecisions(managerId: _id, group: _group, days: _days);

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set(VoidCallback change) {
    setState(change);
    _cubit.load();
  }

  AdminTone _outcomeTone(String o) => switch (o) {
        'approved' || 'accept' || 'confirm' => AdminTone.success,
        'rejected' || 'reject' => AdminTone.danger,
        'held' || 'redirect' => AdminTone.warning,
        _ => AdminTone.neutral,
      };

  @override
  Widget build(BuildContext context) {
    final name = widget.row.str('name', '#$_id');
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0.5,
        title: Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ),
      body: AdminRemoteView<AdminJson>(
        cubit: _cubit,
        builder: (context, d) {
          final groups = asJsonList(d['groups']);
          final items = asJsonList(d['items']);
          return [
            AdminCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text([widget.row.str('kindAr'), widget.row.str('managerAreas')].where((x) => x.isNotEmpty).join(' • '),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text([widget.row.str('phone'), widget.row.str('email')].where((x) => x.isNotEmpty).join(' • '),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  AdminChip(
                      label: adminText(context,
                          ar: 'مشرفين ${widget.row.integer('supervisorsCount')}',
                          en: '${widget.row.integer('supervisorsCount')} supervisors'),
                      tone: AdminTone.info),
                  AdminChip(
                      label: widget.row.flag('isOnline')
                          ? adminText(context, ar: 'متصل', en: 'Online')
                          : adminText(context, ar: 'آخر نشاط ${adminAgo(context, widget.row.date('lastActivityAt'))}',
                              en: 'Last active ${adminAgo(context, widget.row.date('lastActivityAt'))}'),
                      tone: widget.row.flag('isOnline') ? AdminTone.success : AdminTone.neutral),
                  if (widget.row.flag('isFrozen'))
                    AdminChip(label: adminText(context, ar: 'موقوف', en: 'Suspended'), tone: AdminTone.danger),
                ]),
              ]),
            ),
            AdminSectionTitle(icon: Icons.bolt_outlined, title: adminText(context, ar: 'المتابعة والإجراءات', en: 'Follow-up & actions')),
            AdminListRow(
              icon: Icons.hourglass_top_rounded,
              color: AppColors.warning,
              title: adminText(context, ar: 'المتعلّق عند مشرفينه', en: 'Waiting at his supervisors'),
              subtitle: adminText(context,
                  ar: 'كل مشرف: واقف عنده إيه وأقدم واحدة والمتأخر (أكتر من 24 ساعة)، وتقرير المقبول والمرفوض',
                  en: 'Per supervisor: what waits, the oldest, the late ones (24h+), and the approved/rejected report'),
              onTap: () => pushAdminPage(context, TmPendingWorkScreen(managerId: _id, title: name)),
            ),
            const SizedBox(height: 8),
            AdminListRow(
              icon: Icons.monitor_heart_outlined,
              color: AppColors.info,
              title: adminText(context, ar: 'متابعة لحظية وملفه', en: 'Live follow-up & file'),
              subtitle: adminText(context,
                  ar: 'نشاطه هو ومشرفينه بالوقت، تصعيداته، ومن الملف: إيقاف، كلمة سر، رسالة، حذف',
                  en: 'His and his team activity, escalations, and from the file: suspend, password, message, delete'),
              onTap: () => pushAdminPage(context, HeadManagerFollowScreen(managerId: _id, name: name)),
            ),
            const SizedBox(height: 8),
            AdminListRow(
              icon: Icons.forum_outlined,
              color: AppColors.success,
              title: adminText(context, ar: 'تواصل معاه', en: 'Contact'),
              subtitle: adminText(context, ar: 'إشعار مباشر، محادثة، اتصال، وسجل رسايلك له', en: 'Notice, chat, call, and your messages to him'),
              onTap: () => pushAdminPage(context, AdminUserDetailsScreen(userId: _id, initialName: name)),
            ),
            AdminSectionTitle(
              icon: Icons.fact_check_outlined,
              title: adminText(context, ar: 'تقرير قراراته', en: 'His decisions'),
              trailing: '${d.integer('total')}',
            ),
            AdminFilterBar(
              labels: [for (final days in _dayOptions) adminText(context, ar: 'آخر $days يوم', en: 'Last $days days')],
              selected: _dayOptions.indexOf(_days),
              onSelected: (i) => _set(() => _days = _dayOptions[i]),
            ),
            const SizedBox(height: 8),
            AdminFilterBar(
              labels: [
                adminText(context, ar: 'الكل', en: 'All'),
                for (final g in groups) '${g.str('label')} (${g.integer('count')})',
              ],
              selected: _group == 'all' ? 0 : 1 + groups.indexWhere((g) => g.str('key') == _group),
              onSelected: (i) => _set(() => _group = i == 0 ? 'all' : groups[i - 1].str('key')),
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              AdminEmptyLine(text: adminText(context, ar: 'مفيش قرارات في الفترة دي', en: 'No decisions in this period'))
            else
              for (final it in items) ...[
                AdminCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(it.str('title'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
                      ),
                      const SizedBox(width: 6),
                      AdminChip(
                          label: it.str('actionAr', it.str('action')),
                          tone: _outcomeTone(it.str('outcome', it.str('action')))),
                    ]),
                    const SizedBox(height: 3),
                    Text(
                      [it.str('kindAr'), it.str('supervisorName'), adminAgo(context, it.date('createdAt'))]
                          .where((x) => x.isNotEmpty).join(' • '),
                      style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                    if (it.str('note').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(it.str('note'), maxLines: 3, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    ],
                  ]),
                ),
                const SizedBox(height: 8),
              ],
            if (d.flag('hasMore'))
              Text(
                adminText(context,
                    ar: 'ظاهر أحدث ${items.length} من ${d.integer('total')}. الباقي في «مراجعة قرارات مديرين الحركة».',
                    en: 'Showing the latest ${items.length} of ${d.integer('total')}. The rest are in the decisions review.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
          ];
        },
      ),
    );
  }
}
