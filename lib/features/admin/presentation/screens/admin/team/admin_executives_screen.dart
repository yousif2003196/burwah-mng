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

typedef _ExecData = ({PlatformJson summary, List<PlatformJson> items});

/// المديرين التنفيذيين من السيرفر (`api/Admin/executives`، المرحلة 6) بدل التخزين المحلي:
/// إضافة، تعديل البيانات، إيقاف/تفعيل، كلمة سر جديدة، إنهاء الجلسات، حذف، وسجل نشاط كل واحد.
/// بتتفتح كـ body جوه [pushAdminSubPage].
class AdminExecutivesScreen extends StatefulWidget {
  const AdminExecutivesScreen({super.key});

  @override
  State<AdminExecutivesScreen> createState() => _AdminExecutivesScreenState();
}

class _AdminExecutivesScreenState extends State<AdminExecutivesScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  static const _statuses = ['all', 'active', 'suspended'];
  int _status = 0;
  String _q = '';

  late final _cubit = RemoteCubit<_ExecData>(() => _api.executives(status: _statuses[_status], q: _q))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _add() async {
    final values = await askPuseFields(
      context,
      title: adminText(context, ar: 'مدير تنفيذي جديد', en: 'New executive'),
      confirm: adminText(context, ar: 'إضافة', en: 'Add'),
      note: adminText(context,
          ar: 'بيدخل بالإيميل وكلمة السر دي على حساب المدير التنفيذي بكل صلاحياته.',
          en: 'Signs in with this email and password as an executive with full powers.'),
      fields: [
        puseField(adminText(context, ar: 'الاسم بالكامل', en: 'Full name')),
        puseField(adminText(context, ar: 'الإيميل', en: 'Email')),
        puseField(adminText(context, ar: 'الموبايل', en: 'Phone'), number: true),
        puseField(adminText(context, ar: 'كلمة السر (9+ حروف: كبير وصغير ورقم ورمز)', en: 'Password (9+ chars)'), obscure: true),
        puseField(adminText(context, ar: 'المحافظة (اختياري)', en: 'Governorate (optional)')),
      ],
    );
    if (values == null || !mounted) return;
    final result = await _api.createExecutive(
      fullName: values[0],
      email: values[1],
      phone: values[2],
      password: values[3],
      governorate: values[4],
    );
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(children: [
            AdminFilterBar(
              labels: [
                adminText(context, ar: 'الكل', en: 'All'),
                adminText(context, ar: 'شغالين', en: 'Active'),
                adminText(context, ar: 'موقوفين', en: 'Suspended'),
              ],
              selected: _status,
              onSelected: (i) {
                setState(() => _status = i);
                _cubit.load();
              },
            ),
            const SizedBox(height: 8),
            AdminSearchField(
              hint: adminText(context, ar: 'الاسم أو الإيميل أو الموبايل', en: 'Name, email or phone'),
              onChanged: (v) {
                _q = v;
                _cubit.load();
              },
            ),
          ]),
        ),
        Expanded(
          child: AdminRemoteView<_ExecData>(
            cubit: _cubit,
            builder: (context, data) => [
              AdminStatGrid(cards: [
                AdminStatCard(
                  icon: Icons.badge_outlined,
                  label: adminText(context, ar: 'المديرين التنفيذيين', en: 'Executives'),
                  value: '${data.summary.integer('total')}',
                  color: AppColors.info,
                ),
                AdminStatCard(
                  icon: Icons.pause_circle_outline,
                  label: adminText(context, ar: 'موقوفين', en: 'Suspended'),
                  value: '${data.summary.integer('suspended')}',
                  color: AppColors.danger,
                ),
              ]),
              const SizedBox(height: 12),
              if (data.items.isEmpty)
                AdminEmptyLine(text: adminText(context, ar: 'مفيش مديرين تنفيذيين هنا', en: 'No executives here')),
              for (final e in data.items) ...[
                AdminListRow(
                  icon: Icons.person_pin_outlined,
                  color: e.flag('suspended') ? AppColors.danger : (e.flag('online') ? AppColors.success : AppColors.info),
                  title: e.str('name'),
                  subtitle: [
                    e.str('email'),
                    e.str('phone'),
                    adminText(context,
                        ar: '${e.integer('actionsLast30Days')} إجراء آخر 30 يوم',
                        en: '${e.integer('actionsLast30Days')} actions in 30 days'),
                    if (e.date('lastActionAt') != null)
                      adminText(context,
                          ar: 'آخر نشاط ${adminAgo(context, e.date('lastActionAt'))}',
                          en: 'last active ${adminAgo(context, e.date('lastActionAt'))}'),
                  ].where((x) => x.isNotEmpty).join(' • '),
                  trailing: e.flag('suspended')
                      ? AdminChip(label: adminText(context, ar: 'موقوف', en: 'Suspended'), tone: AdminTone.danger)
                      : null,
                  onTap: () => pushAdminSubPage(
                    context,
                    (ar: e.str('name'), en: e.str('name')),
                    _ExecutiveDetails(api: _api, id: e.integer('id')),
                  ).then((_) => _cubit.load()),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 70),
            ],
          ),
        ),
      ]),
      PositionedDirectional(
        end: 16,
        bottom: 16,
        child: FloatingActionButton.extended(
          heroTag: 'add_executive',
          onPressed: _add,
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: Text(adminText(context, ar: 'إضافة', en: 'Add')),
        ),
      ),
    ]);
  }
}

class _ExecutiveDetails extends StatefulWidget {
  const _ExecutiveDetails({required this.api, required this.id});

  final AdminPlatformApi api;
  final int id;

  @override
  State<_ExecutiveDetails> createState() => _ExecutiveDetailsState();
}

class _ExecutiveDetailsState extends State<_ExecutiveDetails> {
  late final _cubit = RemoteCubit<({PlatformJson row, List<PlatformJson> activity})>(() => widget.api.executive(widget.id))
    ..load();

  @override
  void dispose() {
    _cubit.close();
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

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<({PlatformJson row, List<PlatformJson> activity})>(
      cubit: _cubit,
      builder: (context, data) {
        final e = data.row;
        final suspended = e.flag('suspended');
        return [
          AdminCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(e.str('name'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.ink)),
                ),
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
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: AdminPrimaryButton(label: adminText(context, ar: 'تعديل', en: 'Edit'), onPressed: () => _edit(e))),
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
}
