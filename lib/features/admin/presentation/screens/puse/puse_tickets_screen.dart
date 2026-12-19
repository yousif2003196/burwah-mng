import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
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
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

/// أقسام التذاكر كما في السيرفر (TicketCategory).
const _ticketCategories = <(String, ({String ar, String en}))>[
  ('', (ar: 'كل الأقسام', en: 'All sections')),
  ('NewProducts', (ar: 'المنتجات الجديدة', en: 'New products')),
  ('UsedProducts', (ar: 'المستعمل', en: 'Used')),
  ('Services', (ar: 'الخدمات', en: 'Services')),
  ('Wasalny', (ar: 'وصلني والمطار', en: 'Wasalny & airport')),
  ('Merchants', (ar: 'التجار', en: 'Merchants')),
  ('Couriers', (ar: 'المناديب', en: 'Couriers')),
  ('BossOfSupervisors', (ar: 'المدير التنفيذي', en: 'Executive')),
  ('General', (ar: 'عام', en: 'General')),
];

/// PUSE — تذاكر الدعم الفني (المرحلة 6، من السيرفر `api/Admin/platform/tickets`):
/// كل التذاكر من كل الأقسام والمستويات، بالأرقام والفلاتر، وصفحة لكل تذكرة فيها
/// الرد على صاحبها (إشعار)، الإغلاق بقرار، والتوزيع على قسم/مستوى/أولوية، وسجلها.
class PuseTicketsScreen extends StatefulWidget {
  const PuseTicketsScreen({super.key});

  @override
  State<PuseTicketsScreen> createState() => _PuseTicketsScreenState();
}

class _PuseTicketsScreenState extends State<PuseTicketsScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  static const _statuses = ['open', 'closed', 'all'];
  static const _levels = <int?>[null, 2, 1, 0];
  int _status = 0;
  int _level = 0;
  int _category = 0;
  String _q = '';

  late final _cubit = RemoteCubit<(PlatformJson, PlatformPage)>(
    () => loadBoth(
      _api.ticketsSummary(),
      _api.tickets(
        status: _statuses[_status],
        level: _levels[_level],
        category: _ticketCategories[_category].$1,
        q: _q,
      ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'تذاكر الدعم الفني', en: 'Support tickets')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(children: [
            AdminFilterBar(
              labels: [
                adminText(context, ar: 'المفتوحة', en: 'Open'),
                adminText(context, ar: 'المقفولة', en: 'Closed'),
                adminText(context, ar: 'الكل', en: 'All'),
              ],
              selected: _status,
              onSelected: (i) => _set(() => _status = i),
            ),
            const SizedBox(height: 8),
            AdminFilterBar(
              labels: [
                adminText(context, ar: 'كل المستويات', en: 'All levels'),
                adminText(context, ar: 'عند الإدارة', en: 'At admin'),
                adminText(context, ar: 'عند التنفيذي', en: 'At executive'),
                adminText(context, ar: 'عند المشرف', en: 'At supervisor'),
              ],
              selected: _level,
              onSelected: (i) => _set(() => _level = i),
            ),
            const SizedBox(height: 8),
            AdminFilterBar(
              labels: [for (final c in _ticketCategories) adminText(context, ar: c.$2.ar, en: c.$2.en)],
              selected: _category,
              onSelected: (i) => _set(() => _category = i),
            ),
            const SizedBox(height: 8),
            AdminSearchField(
              hint: adminText(context, ar: 'رقم التذكرة أو العنوان أو الاسم أو الموبايل', en: 'Ticket no., title, name or phone'),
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
                    icon: Icons.mark_email_unread_outlined,
                    label: adminText(context, ar: 'جديدة', en: 'New'),
                    value: '${s.integer('open')}',
                    note: adminText(context, ar: 'جارية ${s.integer('inProgress')}', en: 'In progress ${s.integer('inProgress')}'),
                    color: AppColors.info,
                  ),
                  AdminStatCard(
                    icon: Icons.priority_high_rounded,
                    label: adminText(context, ar: 'متأخرة +48 ساعة', en: 'Late 48h+'),
                    value: '${s.integer('late')}',
                    note: adminText(context, ar: 'عاجلة ${s.integer('urgent')}', en: 'Urgent ${s.integer('urgent')}'),
                    color: AppColors.danger,
                  ),
                  AdminStatCard(
                    icon: Icons.admin_panel_settings_outlined,
                    label: adminText(context, ar: 'عند الإدارة', en: 'At admin'),
                    value: '${s.integer('atAdmin')}',
                    note: adminText(context, ar: 'عند التنفيذي ${s.integer('atHead')}', en: 'At executive ${s.integer('atHead')}'),
                    color: AppColors.warning,
                  ),
                  AdminStatCard(
                    icon: Icons.task_alt_rounded,
                    label: adminText(context, ar: 'مقفولة (فتحت آخر 7 أيام)', en: 'Closed (opened last 7d)'),
                    value: '${s.integer('closedLast7Days')}',
                    color: AppColors.success,
                  ),
                ]),
                const SizedBox(height: 12),
                AdminSectionTitle(
                  icon: Icons.support_agent_outlined,
                  title: adminText(context, ar: 'التذاكر', en: 'Tickets'),
                  trailing: '${page.total}',
                ),
                if (page.items.isEmpty) AdminEmptyLine(text: adminText(context, ar: 'مفيش تذاكر هنا', en: 'No tickets here')),
                for (final t in page.items) ...[
                  AdminListRow(
                    icon: t.str('status') == 'closed' ? Icons.check_circle_outline : Icons.confirmation_number_outlined,
                    color: t.str('status') == 'closed'
                        ? AppColors.success
                        : (t.flag('late') || t.integer('priority') == 2 ? AppColors.danger : AppColors.info),
                    title: '${t.str('code')} • ${t.str('title')}',
                    subtitle: [t.str('categoryAr'), t.str('levelAr'), t.str('name'), adminAgo(context, t.date('createdAt'))]
                        .where((x) => x.isNotEmpty)
                        .join(' • '),
                    trailing: t.str('status') == 'closed'
                        ? AdminChip(label: adminText(context, ar: 'مقفولة', en: 'Closed'), tone: AdminTone.success)
                        : t.flag('late')
                            ? AdminChip(label: adminText(context, ar: 'متأخرة', en: 'Late'), tone: AdminTone.danger)
                            : null,
                    onTap: () => pushAdminSubPage(
                      context,
                      (ar: t.str('code'), en: t.str('code')),
                      _TicketDetails(api: _api, id: t.integer('id')),
                    ).then((_) => _cubit.load()),
                  ),
                  const SizedBox(height: 8),
                ],
              ];
            },
          ),
        ),
      ]),
    );
  }
}

class _TicketDetails extends StatefulWidget {
  const _TicketDetails({required this.api, required this.id});

  final AdminPlatformApi api;
  final int id;

  @override
  State<_TicketDetails> createState() => _TicketDetailsState();
}

class _TicketDetailsState extends State<_TicketDetails> {
  late final _cubit = RemoteCubit<({PlatformJson row, List<PlatformJson> history})>(() => widget.api.ticket(widget.id))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _after(AdminActionResult result) async {
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  Future<void> _reply() async {
    final text = await askAdminText(context,
        title: adminText(context, ar: 'رد على صاحب التذكرة', en: 'Reply to the reporter'),
        hint: adminText(context, ar: 'الرد (بيوصله إشعار)', en: 'Reply (sent as a notification)'),
        confirm: adminText(context, ar: 'إرسال', en: 'Send'),
        minLength: 2);
    if (text != null) await _after(await widget.api.replyTicket(widget.id, text));
  }

  Future<void> _close() async {
    final text = await askAdminText(context,
        title: adminText(context, ar: 'إغلاق التذكرة', en: 'Close ticket'),
        hint: adminText(context, ar: 'القرار (اختياري، بيوصل لصاحبها)', en: 'Decision (optional, sent to the reporter)'),
        confirm: adminText(context, ar: 'إغلاق', en: 'Close'));
    if (text != null) await _after(await widget.api.closeTicket(widget.id, text));
  }

  Future<void> _route(PlatformJson t) async {
    var category = t.str('category');
    var level = t.integer('level');
    var priority = t.integer('priority');
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AlertDialog(
          title: Text(adminText(dialogContext, ar: 'توزيع التذكرة', en: 'Route ticket')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(adminText(dialogContext, ar: 'القسم', en: 'Section'), style: const TextStyle(fontWeight: FontWeight.bold)),
              DropdownButton<String>(
                isExpanded: true,
                value: _ticketCategories.any((c) => c.$1 == category && c.$1.isNotEmpty) ? category : null,
                hint: Text(adminText(dialogContext, ar: 'اختار القسم', en: 'Pick a section')),
                items: [
                  for (final c in _ticketCategories.where((c) => c.$1.isNotEmpty))
                    DropdownMenuItem(value: c.$1, child: Text(adminText(dialogContext, ar: c.$2.ar, en: c.$2.en))),
                ],
                onChanged: (v) => setLocal(() => category = v ?? category),
              ),
              const SizedBox(height: 8),
              Text(adminText(dialogContext, ar: 'عند مين', en: 'Assigned to'), style: const TextStyle(fontWeight: FontWeight.bold)),
              for (final l in const [0, 1, 2])
                RadioListTile<int>(
                  dense: true,
                  value: l,
                  groupValue: level,
                  onChanged: (v) => setLocal(() => level = v ?? level),
                  title: Text(switch (l) {
                    1 => adminText(dialogContext, ar: 'المدير التنفيذي', en: 'Executive'),
                    2 => adminText(dialogContext, ar: 'الإدارة العليا (أنا)', en: 'Top management (me)'),
                    _ => adminText(dialogContext, ar: 'مشرف القسم', en: 'Section supervisor'),
                  }),
                ),
              Text(adminText(dialogContext, ar: 'الأولوية', en: 'Priority'), style: const TextStyle(fontWeight: FontWeight.bold)),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text(adminText(dialogContext, ar: 'عادية', en: 'Normal'))),
                  ButtonSegment(value: 1, label: Text(adminText(dialogContext, ar: 'مهمة', en: 'High'))),
                  ButtonSegment(value: 2, label: Text(adminText(dialogContext, ar: 'عاجلة', en: 'Urgent'))),
                ],
                selected: {priority},
                onSelectionChanged: (v) => setLocal(() => priority = v.first),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel'))),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(adminText(dialogContext, ar: 'توزيع', en: 'Route'))),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await _after(await widget.api.routeTicket(widget.id,
        category: category.isEmpty ? null : category, level: level, priority: priority));
  }

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<({PlatformJson row, List<PlatformJson> history})>(
      cubit: _cubit,
      builder: (context, data) {
        final t = data.row;
        final closed = t.str('status') == 'closed';
        String? ref(String key, String ar, String en) =>
            t.intOrNull(key) == null ? null : adminText(context, ar: '$ar #${t.integer(key)}', en: '$en #${t.integer(key)}');
        final refs = [
          ref('orderId', 'طلب', 'Order'),
          ref('serviceRequestId', 'طلب خدمة', 'Service request'),
          ref('advertisementId', 'إعلان', 'Ad'),
          ref('auctionId', 'مزاد', 'Auction'),
          ref('againstSupervisorId', 'شكوى ضد المشرف', 'Against supervisor'),
        ].whereType<String>().join(' • ');
        return [
          AdminCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t.str('title'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.ink)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                AdminChip(label: t.str('categoryAr'), tone: AdminTone.info),
                AdminChip(label: t.str('levelAr'), tone: AdminTone.neutral),
                if (t.integer('priority') == 2) AdminChip(label: adminText(context, ar: 'عاجلة', en: 'Urgent'), tone: AdminTone.danger),
                if (t.flag('late')) AdminChip(label: adminText(context, ar: 'متأخرة', en: 'Late'), tone: AdminTone.danger),
                if (closed) AdminChip(label: adminText(context, ar: 'مقفولة', en: 'Closed'), tone: AdminTone.success),
              ]),
              const SizedBox(height: 10),
              SelectableText(t.str('description'), style: TextStyle(fontSize: 13, color: AppColors.ink)),
              const SizedBox(height: 10),
              PuseInfoLine(adminText(context, ar: 'صاحبها', en: 'Reporter'), t.str('name')),
              PuseInfoLine(adminText(context, ar: 'الموبايل', en: 'Phone'), t.str('phone')),
              PuseInfoLine(adminText(context, ar: 'الإيميل', en: 'Email'), t.str('email')),
              PuseInfoLine(adminText(context, ar: 'مربوطة بـ', en: 'Linked to'), refs),
              PuseInfoLine(adminText(context, ar: 'اتفتحت', en: 'Opened'), puseDate(t.date('createdAt'))),
              PuseInfoLine(adminText(context, ar: 'القرار', en: 'Decision'), t.str('resolution')),
              if (t.intOrNull('userId') != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => pushAdminPage(
                        context, AdminUserDetailsScreen(userId: t.integer('userId'), initialName: t.str('name'))),
                    icon: const Icon(Icons.person_outline, size: 16),
                    label: Text(adminText(context, ar: 'بياناته والتواصل معاه', en: 'Profile & contact')),
                  ),
                ),
            ]),
          ),
          if (!closed) ...[
            const SizedBox(height: 10),
            AdminPrimaryButton(label: adminText(context, ar: 'رد على صاحبها', en: 'Reply'), onPressed: _reply),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: AdminPrimaryButton(
                    outlined: true, label: adminText(context, ar: 'توزيع', en: 'Route'), onPressed: () => _route(t)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AdminPrimaryButton(
                    outlined: true,
                    color: AppColors.success,
                    label: adminText(context, ar: 'إغلاق بقرار', en: 'Close with decision'),
                    onPressed: _close),
              ),
            ]),
          ],
          const SizedBox(height: 14),
          AdminSectionTitle(icon: Icons.history_rounded, title: adminText(context, ar: 'السجل', en: 'History')),
          if (data.history.isEmpty)
            AdminEmptyLine(text: adminText(context, ar: 'مفيش إجراءات عليها لسه', en: 'No actions yet')),
          for (final h in data.history) ...[
            AdminListRow(
              icon: Icons.edit_note_rounded,
              color: AppColors.textSecondary,
              title: [h.str('by'), h.str('details', h.str('subject'))].where((x) => x.isNotEmpty).join(': '),
              subtitle: puseDate(h.date('at')),
            ),
            const SizedBox(height: 6),
          ],
        ];
      },
    );
  }
}
