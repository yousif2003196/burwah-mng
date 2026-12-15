import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_ops_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';

/// التصعيدات من السيرفر (`api/Admin/escalations`) بدل المخزن المحلي (نقطة 10):
/// المستني قرار الأدمن، والمفتوح عند أي حد، والأرشيف. كل تصعيد بيفتح صفحة فيها التفاصيل والسجل
/// والإجراءات: حسم نهائي / رجّعه للمدير التنفيذي / رجّعه لنفس المشرف / أسنده لمشرف تختاره.
class AdminServerEscalationsScreen extends StatefulWidget {
  const AdminServerEscalationsScreen({super.key});

  @override
  State<AdminServerEscalationsScreen> createState() => _AdminServerEscalationsScreenState();
}

typedef _EscData = ({List<AdminJson> rows, AdminJson summary});

class _AdminServerEscalationsScreenState extends State<AdminServerEscalationsScreen> {
  static const _statuses = ['pending', 'open', 'decided', 'all'];
  static const _departments = <String?>[null, 'products', 'used', 'services', 'merchant', 'couriers', 'traffic'];

  final _api = AdminOpsApi(sl<OpsApi>());
  int _status = 0;
  int _department = 0;
  late final _cubit = RemoteCubit<_EscData>(_load)..load();

  Future<Either<Failure, _EscData>> _load() async {
    final rows = await _api.escalations(status: _statuses[_status], department: _departments[_department]);
    final summary = await _api.escalationsSummary();
    return rows.map((r) => (rows: r, summary: summary.getOrElse(() => const <String, dynamic>{})));
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _set(VoidCallback change) {
    setState(change);
    _cubit.load();
  }

  String _depLabel(BuildContext context, String? d) => switch (d) {
        'products' => adminText(context, ar: 'المنتجات', en: 'Products'),
        'used' => adminText(context, ar: 'المستعمل', en: 'Used'),
        'services' => adminText(context, ar: 'الخدمات', en: 'Services'),
        'merchant' => adminText(context, ar: 'التجار', en: 'Merchants'),
        'couriers' => adminText(context, ar: 'المناديب', en: 'Couriers'),
        'traffic' => adminText(context, ar: 'الحركة', en: 'Traffic'),
        _ => adminText(context, ar: 'كل الأقسام', en: 'All departments'),
      };

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<_EscData>(
      cubit: _cubit,
      builder: (context, d) {
        final s = d.summary;
        return [
          AdminStatGrid(cards: [
            AdminStatCard(
              icon: Icons.gavel_rounded,
              label: adminText(context, ar: 'مستني قرارك', en: 'Awaiting you'),
              value: '${s.integer('awaitingAdmin')}',
              color: AppColors.danger,
            ),
            AdminStatCard(
              icon: Icons.admin_panel_settings_outlined,
              label: adminText(context, ar: 'عند المدير التنفيذي', en: 'At the head'),
              value: '${s.integer('atHead')}',
              color: AppColors.warning,
            ),
            AdminStatCard(
              icon: Icons.alt_route_outlined,
              label: adminText(context, ar: 'عند مديرين الحركة', en: 'At traffic managers'),
              value: '${s.integer('atManagers')}',
              color: AppColors.info,
            ),
            AdminStatCard(
              icon: Icons.assignment_ind_outlined,
              label: adminText(context, ar: 'مسندة لمشرفين', en: 'Assigned'),
              value: '${s.integer('assigned')}',
              color: AppColors.success,
              note: adminText(context,
                  ar: 'اتحسم آخر 30 يوم: ${s.integer('resolvedLast30Days')}',
                  en: 'Resolved in 30 days: ${s.integer('resolvedLast30Days')}'),
            ),
          ]),
          const SizedBox(height: 12),
          AdminFilterBar(
            labels: [
              adminText(context, ar: 'مستني قرارك', en: 'Awaiting you'),
              adminText(context, ar: 'المفتوح كله', en: 'All open'),
              adminText(context, ar: 'قراراتي', en: 'My decisions'),
              adminText(context, ar: 'الكل', en: 'All'),
            ],
            selected: _status,
            onSelected: (i) => _set(() => _status = i),
          ),
          const SizedBox(height: 8),
          AdminFilterBar(
            labels: [for (final dep in _departments) _depLabel(context, dep)],
            selected: _department,
            onSelected: (i) => _set(() => _department = i),
          ),
          AdminSectionTitle(
            icon: Icons.warning_amber_rounded,
            title: adminText(context, ar: 'التصعيدات', en: 'Escalations'),
            trailing: '${d.rows.length}',
          ),
          if (d.rows.isEmpty)
            AdminEmptyLine(
                text: adminText(context, ar: 'مفيش تصعيدات هنا', en: 'No escalations here'))
          else
            for (final row in d.rows) ...[
              _EscalationCard(
                row: row,
                onTap: () async {
                  await Navigator.of(context).push<void>(MaterialPageRoute(
                    builder: (_) => AdminEscalationDetailsScreen(id: row.integer('id'), api: _api),
                  ));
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

AdminTone _stageTone(String stage) => switch (stage) {
      'admin' => AdminTone.danger,
      'resolved' => AdminTone.success,
      'assigned' || 'returned' => AdminTone.info,
      _ => AdminTone.warning,
    };

class _EscalationCard extends StatelessWidget {
  const _EscalationCard({required this.row, required this.onTap});

  final AdminJson row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final place = [row.str('departmentName'), row.str('governorate')].where((x) => x.isNotEmpty).join(' • ');
    return AdminCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              row.str('title', '#${row.integer('id')}'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.ink),
            ),
          ),
          const SizedBox(width: 8),
          AdminChip(label: row.str('stageText'), tone: _stageTone(row.str('stage'))),
        ]),
        const SizedBox(height: 4),
        if (place.isNotEmpty) Text(place, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        if (row.str('reason').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(row.str('reason'), maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.ink)),
        ],
        const SizedBox(height: 6),
        Text(
          adminText(context,
              ar: 'صعّده: ${row.str('supervisorName', '—')} • ${adminAgo(context, row.date('createdAt'))}',
              en: 'By: ${row.str('supervisorName', '—')} • ${adminAgo(context, row.date('createdAt'))}'),
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
        ),
        Text(
          [
            adminText(context, ar: 'واقف عند: ${row.str('stageText', '—')}', en: 'Waiting at: ${row.str('stageText', '—')}'),
            if (row.str('decidedByName').isNotEmpty)
              adminText(context, ar: 'أخد إجراء: ${row.str('decidedByName')}', en: 'Acted: ${row.str('decidedByName')}'),
          ].join(' • '),
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
        ),
      ]),
    );
  }
}

/// صفحة تصعيد واحد: التفاصيل، مين صعّده ومين رفعه للأدمن، السجل، والإجراءات.
class AdminEscalationDetailsScreen extends StatefulWidget {
  const AdminEscalationDetailsScreen({super.key, required this.id, required this.api});

  final int id;
  final AdminOpsApi api;

  @override
  State<AdminEscalationDetailsScreen> createState() => _AdminEscalationDetailsScreenState();
}

class _AdminEscalationDetailsScreenState extends State<AdminEscalationDetailsScreen> {
  late final _cubit = RemoteCubit<AdminEscalationDetails>(() => widget.api.escalation(widget.id))..load();
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _run(Future<AdminActionResult> Function() call) async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await call();
    if (!mounted) return;
    setState(() => _busy = false);
    showAdminResult(context, result);
    if (result.ok) await _cubit.load();
  }

  Future<void> _decide(String decision) async {
    final resolve = decision == 'resolve';
    final note = await askAdminText(
      context,
      title: resolve
          ? adminText(context, ar: 'حسم نهائي', en: 'Final decision')
          : adminText(context, ar: 'رجوع للمدير التنفيذي', en: 'Back to the head'),
      body: resolve
          ? adminText(context,
              ar: 'القرار بيوصل للمشرف والمدير التنفيذي والتصعيد بيتقفل.',
              en: 'The decision reaches the supervisor and the head, and the escalation closes.')
          : adminText(context,
              ar: 'التصعيد بيرجع للمدير التنفيذي يكمل فيه بتوجيهك.',
              en: 'The escalation goes back to the head with your direction.'),
      hint: adminText(context, ar: 'قرارك أو توجيهك', en: 'Your decision or direction'),
      confirm: adminText(context, ar: 'تأكيد', en: 'Confirm'),
      minLength: 3,
    );
    if (note == null) return;
    await _run(() => widget.api.decideEscalation(widget.id, decision: decision, note: note));
  }

  Future<void> _returnToOrigin(AdminJson row) async {
    final note = await askAdminText(
      context,
      title: adminText(context, ar: 'رجّعه لنفس المشرف', en: 'Back to the same supervisor'),
      body: adminText(context,
          ar: 'التصعيد هيرجع لـ ${row.str('supervisorName', 'المشرف')} اللي صعّده.',
          en: 'The escalation goes back to ${row.str('supervisorName', 'the supervisor')}.'),
      hint: adminText(context, ar: 'توجيه للمشرف (اختياري)', en: 'Direction (optional)'),
      confirm: adminText(context, ar: 'رجّعه', en: 'Return'),
    );
    if (note == null) return;
    await _run(() => widget.api.reassignEscalation(widget.id, note: note));
  }

  Future<void> _assign(AdminJson row) async {
    final picked = await showModalBottomSheet<AdminJson>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _AssigneePicker(api: widget.api, department: row.str('department')),
    );
    if (picked == null || !mounted) return;
    final note = await askAdminText(
      context,
      title: adminText(context, ar: 'إسناد لـ ${picked.str('name')}', en: 'Assign to ${picked.str('name')}'),
      hint: adminText(context, ar: 'توجيه للمشرف (اختياري)', en: 'Direction (optional)'),
      confirm: adminText(context, ar: 'إسناد', en: 'Assign'),
    );
    if (note == null) return;
    await _run(() => widget.api.reassignEscalation(widget.id, supervisorId: picked.integer('id'), note: note));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0.5,
        title: Text(adminText(context, ar: 'تصعيد #${widget.id}', en: 'Escalation #${widget.id}'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        bottom: _busy
            ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2))
            : null,
      ),
      body: AdminRemoteView<AdminEscalationDetails>(
        cubit: _cubit,
        builder: (context, d) => _body(context, d),
      ),
    );
  }

  List<Widget> _body(BuildContext context, AdminEscalationDetails d) {
    final row = d.row;
    String line(String ar, String en, String value) => value.isEmpty ? '' : '${adminText(context, ar: ar, en: en)}: $value';
    final facts = [
      line('القسم', 'Department', row.str('departmentName')),
      line('المحافظة', 'Governorate', row.str('governorate')),
      line('المرجع', 'Reference', row.str('refKey')),
      line('صعّده', 'Escalated by', row.str('supervisorName')),
      line('مدير الحركة', 'Traffic manager', row.str('managerName')),
      line('أخد عليه إجراء', 'Acted on by', row.str('decidedByName')),
      line('رفعه للأدمن', 'Raised to admin by', row.str('headEscalatedByName')),
      line('مسند لـ', 'Assigned to', row.str('assignedSupervisorName')),
    ].where((x) => x.isNotEmpty).toList();
    final canDecide = row.flag('canDecide');
    final canReassign = row.flag('canReassign');
    return [
      AdminCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(row.str('title', '#${widget.id}'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.ink)),
            ),
            AdminChip(label: row.str('stageText'), tone: _stageTone(row.str('stage'))),
          ]),
          const SizedBox(height: 8),
          for (final f in facts)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(f, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
          if (row.str('reason').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(adminText(context, ar: 'سبب التصعيد', en: 'Reason'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text(row.str('reason'), style: TextStyle(fontSize: 13, color: AppColors.ink)),
          ],
          if (row.str('decisionNote').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(adminText(context, ar: 'آخر ملاحظة', en: 'Last note'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text('${row.str('decisionNote')}${row.str('decidedByName').isEmpty ? '' : ' — ${row.str('decidedByName')}'}',
                style: TextStyle(fontSize: 13, color: AppColors.ink)),
          ],
          if (row.str('adminDecisionNote').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(adminText(context, ar: 'قرارك', en: 'Your decision'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text(row.str('adminDecisionNote'), style: TextStyle(fontSize: 13, color: AppColors.ink)),
          ],
        ]),
      ),
      if (canDecide || canReassign) ...[
        AdminSectionTitle(icon: Icons.gavel_rounded, title: adminText(context, ar: 'الإجراءات', en: 'Actions')),
        if (canDecide) ...[
          AdminPrimaryButton(
            label: adminText(context, ar: 'حسم نهائي', en: 'Final decision'),
            onPressed: () => _decide('resolve'),
          ),
          const SizedBox(height: 8),
          AdminPrimaryButton(
            label: adminText(context, ar: 'رجّعه للمدير التنفيذي', en: 'Back to the head'),
            outlined: true,
            onPressed: () => _decide('return_head'),
          ),
          const SizedBox(height: 8),
        ],
        if (canReassign) ...[
          AdminPrimaryButton(
            label: adminText(context, ar: 'رجّعه لنفس المشرف', en: 'Back to the same supervisor'),
            outlined: true,
            color: AppColors.info,
            onPressed: () => _returnToOrigin(row),
          ),
          const SizedBox(height: 8),
          AdminPrimaryButton(
            label: adminText(context, ar: 'أسنده لمشرف تختاره', en: 'Assign to a supervisor'),
            outlined: true,
            color: AppColors.success,
            onPressed: () => _assign(row),
          ),
        ],
      ],
      AdminSectionTitle(
        icon: Icons.history_rounded,
        title: adminText(context, ar: 'السجل', en: 'History'),
        trailing: '${d.history.length}',
      ),
      if (d.history.isEmpty)
        AdminEmptyLine(text: adminText(context, ar: 'مفيش سجل لسه', en: 'No history yet'))
      else
        for (final h in d.history)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AdminCard(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h.str('subject', h.str('actionKey')),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
                if (h.str('details').isNotEmpty)
                  Text(h.str('details'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text('${h.str('supervisorName')} • ${adminAgo(context, h.date('createdAt'))}',
                    style: TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
              ]),
            ),
          ),
    ];
  }
}

/// اختيار المشرف أو مدير الحركة اللي هيتسند له التصعيد (نفس القسم الأول، ومعاه عدد المفتوح عنده).
class _AssigneePicker extends StatefulWidget {
  const _AssigneePicker({required this.api, required this.department});

  final AdminOpsApi api;
  final String department;

  @override
  State<_AssigneePicker> createState() => _AssigneePickerState();
}

class _AssigneePickerState extends State<_AssigneePicker> {
  String _q = '';
  late final _cubit =
      RemoteCubit<List<AdminJson>>(() => widget.api.escalationAssignees(q: _q, department: widget.department))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: AdminSearchField(
            hint: adminText(context, ar: 'دوّر بالاسم أو الموبايل', en: 'Search by name or phone'),
            onChanged: (v) {
              _q = v;
              _cubit.load();
            },
          ),
        ),
        Expanded(
          child: AdminRemoteView<List<AdminJson>>(
            cubit: _cubit,
            builder: (context, rows) => [
              if (rows.isEmpty)
                AdminEmptyLine(text: adminText(context, ar: 'مفيش حد', en: 'Nobody found'))
              else
                for (final r in rows) ...[
                  AdminListRow(
                    icon: r.flag('isTrafficManager') ? Icons.alt_route_outlined : Icons.support_agent_outlined,
                    color: r.flag('sameDepartment') ? AppColors.success : AppColors.info,
                    title: r.str('name', '#${r.integer('id')}'),
                    subtitle: [r.str('role'), r.str('governorate'),
                      adminText(context, ar: 'مفتوح عنده: ${r.integer('openCount')}', en: 'Open: ${r.integer('openCount')}')]
                        .where((x) => x.isNotEmpty).join(' • '),
                    trailing: r.flag('sameDepartment')
                        ? AdminChip(label: adminText(context, ar: 'نفس القسم', en: 'Same dept'), tone: AdminTone.success)
                        : null,
                    onTap: () => Navigator.pop(context, r),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        ),
      ]),
    );
  }
}
