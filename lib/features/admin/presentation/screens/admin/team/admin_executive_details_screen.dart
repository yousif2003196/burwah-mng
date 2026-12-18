import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/app/navigation/head_supervisor_tabs_shell.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_load_state.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_overview_cubit.dart';

typedef ExecutiveDetailsData = ({PlatformJson row, List<PlatformJson> activity, PlatformJson? work});

/// كل حاجة عن مدير تنفيذي واحد عند المدير العام:
/// بياناته وحالته، شغله (إجراءاته وقراراته)، اللي رفعه لك ومستني قرارك،
/// المعلّق عند الإدارة التنفيذية، والتحكم الكامل (تعديل، إيقاف، كلمة سر، جلسات، حذف، تواصل،
/// وفتح مكتب الإدارة التنفيذية بصلاحياتك علشان تاخد القرار بنفسك).
/// بتتفتح كـ body جوه [pushAdminSubPage].
class AdminExecutiveDetailsScreen extends StatefulWidget {
  const AdminExecutiveDetailsScreen({super.key, required this.api, required this.id});

  final AdminPlatformApi api;
  final int id;

  @override
  State<AdminExecutiveDetailsScreen> createState() => _AdminExecutiveDetailsScreenState();
}

class _AdminExecutiveDetailsScreenState extends State<AdminExecutiveDetailsScreen> {
  late final _cubit = RemoteCubit<ExecutiveDetailsData>(_loadAll)..load();

  /// المعلّق عند الإدارة التنفيذية كلها (نفس رقم «بانتظار قرارك» في حساب المدير التنفيذي).
  late final BossOverviewCubit _queue = sl<BossOverviewCubit>()..load();

  Future<Either<Failure, ExecutiveDetailsData>> _loadAll() async {
    final results = await Future.wait([
      widget.api.executive(widget.id),
      widget.api.executiveWork(widget.id),
    ]);
    final details = results[0] as Either<Failure, ({PlatformJson row, List<PlatformJson> activity})>;
    final work = results[1] as Either<Failure, PlatformJson>;
    // تقرير الشغل جديد على السيرفر: لو لسه متنزلش الصفحة بتفضل شغالة من غيره.
    return details.map((d) => (row: d.row, activity: d.activity, work: work.fold((_) => null, (w) => w)));
  }

  Future<void> _reload() async {
    await Future.wait([_cubit.load(), _queue.load()]);
  }

  @override
  void dispose() {
    _cubit.close();
    _queue.close();
    super.dispose();
  }

  Future<void> _after(AdminActionResult result, {bool pop = false}) async {
    if (!mounted) return;
    showAdminResult(context, result);
    if (!result.ok) return;
    if (pop) {
      Navigator.of(context).pop();
    } else {
      _cubit.load();
    }
  }

  Future<void> _edit(PlatformJson e) async {
    final values = await askPuseFields(
      context,
      title: adminText(context, ar: 'تعديل البيانات', en: 'Edit details'),
      confirm: adminText(context, ar: 'حفظ', en: 'Save'),
      fields: [
        puseField(adminText(context, ar: 'الاسم بالكامل', en: 'Full name'), initial: e.str('name')),
        puseField(adminText(context, ar: 'الإيميل (بيدخل بيه)', en: 'Email (sign-in)'), initial: e.str('email')),
        puseField(adminText(context, ar: 'الموبايل', en: 'Phone'), initial: e.str('phone'), number: true),
        puseField(adminText(context, ar: 'المحافظة', en: 'Governorate'), initial: e.str('governorate')),
        puseField(adminText(context, ar: 'المدينة', en: 'City'), initial: e.str('city')),
      ],
    );
    if (values == null) return;
    await _after(await widget.api.updateExecutive(widget.id,
        fullName: values[0], email: values[1], phone: values[2], governorate: values[3], city: values[4]));
  }

  Future<void> _suspendOrReactivate(bool suspended) async {
    if (suspended) {
      final ok = await confirmPuse(context,
          title: adminText(context, ar: 'إعادة التفعيل', en: 'Reactivate'),
          body: adminText(context, ar: 'الحساب هيرجع يدخل بكل صلاحياته.', en: 'The account can sign in again with full powers.'),
          confirm: adminText(context, ar: 'تفعيل', en: 'Reactivate'));
      if (ok) await _after(await widget.api.reactivateExecutive(widget.id));
      return;
    }
    final reason = await askAdminText(context,
        title: adminText(context, ar: 'إيقاف الحساب', en: 'Suspend account'),
        hint: adminText(context, ar: 'السبب', en: 'Reason'),
        body: adminText(context, ar: 'جلساته هتتقفل فورًا ومش هيقدر يدخل.', en: 'His sessions end now and he cannot sign in.'),
        confirm: adminText(context, ar: 'إيقاف', en: 'Suspend'),
        minLength: 3,
        danger: true);
    if (reason != null) await _after(await widget.api.suspendExecutive(widget.id, reason));
  }

  Future<void> _password() async {
    final values = await askPuseFields(
      context,
      title: adminText(context, ar: 'كلمة سر جديدة', en: 'New password'),
      confirm: adminText(context, ar: 'تغيير', en: 'Change'),
      note: adminText(context, ar: 'كل جلساته هتتقفل ويدخل بالجديدة.', en: 'All sessions end; he signs in with the new one.'),
      fields: [puseField(adminText(context, ar: 'كلمة السر (9+ حروف)', en: 'Password (9+ chars)'), obscure: true)],
    );
    if (values != null) await _after(await widget.api.resetExecutivePassword(widget.id, values[0]));
  }

  Future<void> _endSessions() async {
    final ok = await confirmPuse(context,
        title: adminText(context, ar: 'إنهاء الجلسات', en: 'End sessions'),
        body: adminText(context, ar: 'هيخرج من كل الأجهزة.', en: 'Signs him out on every device.'),
        confirm: adminText(context, ar: 'إنهاء', en: 'End'));
    if (ok) await _after(await widget.api.endExecutiveSessions(widget.id));
  }

  Future<void> _delete() async {
    final reason = await askAdminText(context,
        title: adminText(context, ar: 'حذف المدير التنفيذي', en: 'Delete executive'),
        hint: adminText(context, ar: 'السبب', en: 'Reason'),
        body: adminText(context,
            ar: 'الحساب هيتقفل نهائي والإيميل يتحرر. سجل قراراته بيفضل باسمه.',
            en: 'The account is closed for good and the email freed. His decision log stays.'),
        confirm: adminText(context, ar: 'حذف', en: 'Delete'),
        minLength: 3,
        danger: true);
    if (reason != null) await _after(await widget.api.deleteExecutive(widget.id, reason), pop: true);
  }

  /// يفتح واجهة المدير التنفيذي كاملة بحساب الأدمن (السيرفر بيقبل الأدمن على كل endpoints الإدارة التنفيذية)،
  /// علشان ياخد أي قرار معلّق بنفسه. «خروج» من جوه بيرجع للصفحة دي.
  Future<void> _openOffice() async {
    final here = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    await navigator.push(MaterialPageRoute<void>(
      builder: (_) => HeadSupervisorTabsShell(
        onLogout: () => navigator.popUntil((route) => route == here || route.isFirst),
      ),
    ));
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<ExecutiveDetailsData>(
      cubit: _cubit,
      builder: (context, data) {
        final e = data.row;
        final suspended = e.flag('suspended');
        final work = data.work;
        return [
          _profileCard(e, suspended, work),
          const SizedBox(height: 10),
          ..._controls(e, suspended),
          if (work != null) ..._workSection(work),
          ..._queueSection(work),
          const SizedBox(height: 14),
          AdminSectionTitle(icon: Icons.history_rounded, title: adminText(context, ar: 'النشاط والسجل', en: 'Activity & log')),
          if (data.activity.isEmpty) AdminEmptyLine(text: adminText(context, ar: 'مفيش نشاط مسجل', en: 'No recorded activity')),
          for (final a in data.activity) ...[
            AdminListRow(
              icon: Icons.edit_note_rounded,
              color: AppColors.textSecondary,
              title: a.str('subject'),
              subtitle: [a.str('by'), puseDate(a.date('at')), a.str('details')].where((x) => x.isNotEmpty).join(' • '),
            ),
            const SizedBox(height: 6),
          ],
        ];
      },
    );
  }

  Widget _profileCard(PlatformJson e, bool suspended, PlatformJson? work) {
    final online = work?.flag('online') ?? false;
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(e.str('name'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.ink)),
          ),
          if (work != null && !suspended) ...[
            AdminChip(
              label: online ? adminText(context, ar: 'متصل', en: 'Online') : adminText(context, ar: 'مش متصل', en: 'Offline'),
              tone: online ? AdminTone.success : AdminTone.info,
            ),
            const SizedBox(width: 6),
          ],
          AdminChip(
            label: suspended ? adminText(context, ar: 'موقوف', en: 'Suspended') : adminText(context, ar: 'شغال', en: 'Active'),
            tone: suspended ? AdminTone.danger : AdminTone.success,
          ),
        ]),
        const SizedBox(height: 8),
        PuseInfoLine(adminText(context, ar: 'الإيميل', en: 'Email'), e.str('email')),
        PuseInfoLine(adminText(context, ar: 'الموبايل', en: 'Phone'), e.str('phone')),
        PuseInfoLine(adminText(context, ar: 'المحافظة', en: 'Governorate'),
            [e.str('governorate'), e.str('city')].where((x) => x.isNotEmpty).join(' • ')),
        PuseInfoLine(adminText(context, ar: 'اتضاف', en: 'Created'), puseDate(e.date('createdAt'))),
        PuseInfoLine(adminText(context, ar: 'آخر تغيير كلمة سر', en: 'Password changed'), puseDate(e.date('passwordChangedAt'))),

        if (work != null)
          PuseInfoLine(
            adminText(context, ar: 'آخر نشاط', en: 'Last active'),
            work.date('lastActionAt') == null
                ? adminText(context, ar: 'مفيش نشاط لسه', en: 'No activity yet')
                : adminAgo(context, work.date('lastActionAt')),
          ),
      ]),
    );
  }

  List<Widget> _controls(PlatformJson e, bool suspended) => [
        AdminPrimaryButton(
          label: adminText(context, ar: 'افتح مكتب الإدارة التنفيذية وخد القرار بنفسك', en: 'Open the executive office and decide yourself'),
          onPressed: _openOffice,
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: AdminPrimaryButton(outlined: true, label: adminText(context, ar: 'تعديل', en: 'Edit'), onPressed: () => _edit(e))),
          const SizedBox(width: 8),
          Expanded(
            child: AdminPrimaryButton(
              outlined: true,
              label: adminText(context, ar: 'تواصل', en: 'Contact'),
              onPressed: () => pushAdminPage(context, AdminUserDetailsScreen(userId: widget.id, initialName: e.str('name'))),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: AdminPrimaryButton(
              outlined: true,
              label: adminText(context, ar: 'كلمة سر جديدة', en: 'New password'),
              onPressed: _password,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AdminPrimaryButton(
              outlined: true,
              label: adminText(context, ar: 'إنهاء الجلسات', en: 'End sessions'),
              onPressed: _endSessions,
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: AdminPrimaryButton(
              outlined: true,
              color: suspended ? AppColors.success : AppColors.warning,
              label: suspended ? adminText(context, ar: 'إعادة تفعيل', en: 'Reactivate') : adminText(context, ar: 'إيقاف', en: 'Suspend'),
              onPressed: () => _suspendOrReactivate(suspended),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AdminPrimaryButton(
              outlined: true,
              color: AppColors.danger,
              label: adminText(context, ar: 'حذف', en: 'Delete'),
              onPressed: _delete,
            ),
          ),
        ]),
      ];

  /// شغله هو: الإجراءات والقرارات، واللي رفعه لك ومستني قرارك.
  List<Widget> _workSection(PlatformJson work) {
    final decisions = asJson(work['decisions30Days']);
    final waiting = asJsonList(work['waitingAdmin']);
    final waitingCount = work.integer('waitingAdminCount');
    final top = asJsonList(work['topActions']);
    return [
      AdminSectionTitle(icon: Icons.work_history_outlined, title: adminText(context, ar: 'شغله ماشي إزاي', en: 'How his work is going')),
      AdminStatGrid(cards: [
        AdminStatCard(
          icon: Icons.today_outlined,
          label: adminText(context, ar: 'إجراءات آخر 24 ساعة', en: 'Actions, last 24h'),
          value: '${work.integer('actionsToday')}',
          color: AppColors.info,
        ),
        AdminStatCard(
          icon: Icons.date_range_outlined,
          label: adminText(context, ar: 'آخر 7 أيام', en: 'Last 7 days'),
          value: '${work.integer('actions7Days')}',
          color: AppColors.primaryDark,
          note: adminText(context, ar: '30 يوم: ${work.integer('actions30Days')}', en: '30 days: ${work.integer('actions30Days')}'),
        ),
        AdminStatCard(
          icon: Icons.task_alt_rounded,
          label: adminText(context, ar: 'تصعيدات حسمها (30 يوم)', en: 'Escalations resolved (30d)'),
          value: '${decisions.integer('resolved')}',
          color: AppColors.success,
          note: adminText(context,
              ar: 'رجّع للمشرف: ${decisions.integer('returned')}',
              en: 'Returned: ${decisions.integer('returned')}'),
        ),
        AdminStatCard(
          icon: Icons.upload_rounded,
          label: adminText(context, ar: 'رفعها لك (30 يوم)', en: 'Raised to you (30d)'),
          value: '${decisions.integer('raisedToAdmin')}',
          color: AppColors.warning,
        ),
      ]),
      AdminSectionTitle(
        icon: Icons.hourglass_top_rounded,
        title: adminText(context, ar: 'رفعها لك ومستنية قرارك', en: 'Raised to you, awaiting your call'),
        trailing: '$waitingCount',
      ),
      if (waiting.isEmpty)
        AdminEmptyLine(text: adminText(context, ar: 'مفيش حاجة منه مستنية قرارك', en: 'Nothing from him awaits you'))
      else
        for (final w in waiting) ...[
          AdminListRow(
            icon: Icons.gavel_rounded,
            color: AppColors.warning,
            title: w.str('title'),
            subtitle: [w.str('note'), adminAgo(context, w.date('at'))].where((x) => x.isNotEmpty).join(' • '),
          ),
          const SizedBox(height: 6),
        ],
      if (top.isNotEmpty) ...[
        AdminSectionTitle(icon: Icons.leaderboard_outlined, title: adminText(context, ar: 'أكتر شغله (30 يوم)', en: 'Most of his work (30d)')),
        for (final t in top) ...[
          AdminListRow(
            icon: Icons.bolt_rounded,
            color: AppColors.info,
            title: t.str('subject'),
            subtitle: adminText(context,
                ar: '${t.integer('count')} مرة • آخر مرة ${adminAgo(context, t.date('lastAt'))}',
                en: '${t.integer('count')} times • last ${adminAgo(context, t.date('lastAt'))}'),
          ),
          const SizedBox(height: 6),
        ],
      ],
    ];
  }

  /// مين واقف عنده إيه: اللي أخد عليه إجراء هو، واللي واقف عند الإدارة التنفيذية دلوقتي
  /// (مش متقسم على حد: أي مدير تنفيذي يقدر ياخد القرار)، وباقي طلبات الإدارة التنفيذية.
  List<Widget> _queueSection(PlatformJson? work) {
    final queue = work == null ? null : asJson(work['queue']);
    final pending = work == null ? const <PlatformJson>[] : asJsonList(work['pending']);
    final decided = work == null ? const <PlatformJson>[] : asJsonList(work['decided']);
    return [
      if (work != null) ...[
        AdminSectionTitle(
          icon: Icons.task_alt_rounded,
          title: adminText(context, ar: 'اللي أخد عليه إجراء', en: 'What he acted on'),
          trailing: '${decided.length}',
        ),
        if (decided.isEmpty)
          AdminEmptyLine(text: adminText(context, ar: 'لسه مخدش إجراء على تصعيدات', en: 'No escalation decisions yet'))
        else
          for (final d in decided) ...[
            AdminListRow(
              icon: Icons.gavel_rounded,
              color: AppColors.success,
              title: d.str('title'),
              subtitle: [
                d.str('action'),
                d.str('department'),
                d.str('governorate'),
                adminText(context, ar: 'صعّده ${d.str('supervisorName')}', en: 'By ${d.str('supervisorName')}'),
                adminAgo(context, d.date('at')),
                d.str('note'),
              ].where((x) => x.isNotEmpty).join(' • '),
            ),
            const SizedBox(height: 6),
          ],
      ],
      if (queue != null) ...[
        AdminSectionTitle(
          icon: Icons.hourglass_top_rounded,
          title: adminText(context, ar: 'واقف عند الإدارة التنفيذية', en: 'Waiting at executive management'),
          trailing: '${queue.integer('total')}',
        ),
        Text(
          adminText(context,
              ar: 'المدير التنفيذي مش مقيّد بمحافظات: أي واحد من الـ ${queue.integer('executives')} الشغالين يقدر ياخد القرار، وبعد القرار بيبان مين أخده.',
              en: 'Executives are not tied to governorates: any of the ${queue.integer('executives')} active ones can decide, and the decider is shown.'),
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        PuseInfoLine(adminText(context, ar: 'متأخر +24 ساعة', en: 'Late 24h+'), '${queue.integer('over24h')}'),
        if (queue.date('oldestSince') != null)
          PuseInfoLine(adminText(context, ar: 'أقدم واحد', en: 'Oldest'), adminAgo(context, queue.date('oldestSince'))),
        const SizedBox(height: 6),
        for (final p in pending) ...[
          AdminListRow(
            icon: Icons.pending_actions_outlined,
            color: (p.date('since') != null && DateTime.now().difference(p.date('since')!.toLocal()).inHours >= 24)
                ? AppColors.danger
                : AppColors.warning,
            title: p.str('title'),
            subtitle: [
              p.str('department'),
              p.str('governorate'),
              adminText(context, ar: 'صعّده ${p.str('supervisorName')}', en: 'By ${p.str('supervisorName')}'),
              if (p.str('forwardedByName').isNotEmpty)
                adminText(context, ar: 'رفعه ${p.str('forwardedByName')}', en: 'Raised by ${p.str('forwardedByName')}'),
              adminAgo(context, p.date('since')),
            ].where((x) => x.isNotEmpty).join(' • '),
            onTap: _openOffice,
          ),
          const SizedBox(height: 6),
        ],
      ],
      AdminSectionTitle(
        icon: Icons.inbox_outlined,
        title: adminText(context, ar: 'طلبات الإدارة التنفيذية التانية', en: 'Other executive requests'),
      ),
      AdminCard(
        child: BlocBuilder<BossOverviewCubit, BossOverviewState>(
          bloc: _queue,
          builder: (context, state) {
            final snapshot = state is BossLoaded<BossOverviewSnapshot> ? state.data : null;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                adminText(context,
                    ar: 'الشكاوى وطلبات الخدمة ومقدمي الخدمة والعمليات الحرجة اللي مستنية الإدارة التنفيذية.',
                    en: 'Complaints, service requests, providers and critical operations awaiting executive management.'),
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              if (snapshot != null)
                PuseInfoLine(adminText(context, ar: 'مستني قرار', en: 'Awaiting a decision'), '${snapshot.pendingDecisions}')
              else if (state is BossLoadFailure<BossOverviewSnapshot>)
                PuseInfoLine(adminText(context, ar: 'مستني قرار', en: 'Awaiting a decision'),
                    adminText(context, ar: 'تعذر التحميل', en: 'Could not load'))
              else
                const LinearProgressIndicator(minHeight: 2),
              if (snapshot != null)
                PuseInfoLine(adminText(context, ar: 'شكاوى مفتوحة', en: 'Open complaints'), '${snapshot.openComplaints}'),
              if (snapshot != null && snapshot.latestItems.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final item in snapshot.latestItems)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: AdminListRow(
                      icon: Icons.pending_actions_outlined,
                      color: AppColors.warning,
                      title: item.title,
                      subtitle: [_kindLabel(item.kind), item.subtitle].where((x) => x.isNotEmpty).join(' • '),
                      onTap: _openOffice,
                    ),
                  ),
              ],
              const SizedBox(height: 4),
              AdminPrimaryButton(
                outlined: true,
                label: adminText(context, ar: 'افتح الطابور وخد القرار', en: 'Open the queue and decide'),
                onPressed: _openOffice,
              ),
            ]);
          },
        ),
      ),
    ];
  }

  String _kindLabel(BossDecisionKind kind) => switch (kind) {
        BossDecisionKind.serviceRequest => adminText(context, ar: 'طلب خدمة', en: 'Service request'),
        BossDecisionKind.provider => adminText(context, ar: 'مقدم خدمة', en: 'Service provider'),
        BossDecisionKind.usedComplaint => adminText(context, ar: 'شكوى مستعمل', en: 'Used-goods complaint'),
        BossDecisionKind.merchantComplaint => adminText(context, ar: 'شكوى', en: 'Complaint'),
        BossDecisionKind.supervisorEscalation => adminText(context, ar: 'تصعيد مشرف', en: 'Supervisor escalation'),
        BossDecisionKind.operation => adminText(context, ar: 'عملية حرجة', en: 'Critical operation'),
        BossDecisionKind.courier => adminText(context, ar: 'طلب مناديب', en: 'Couriers request'),
      };
}
