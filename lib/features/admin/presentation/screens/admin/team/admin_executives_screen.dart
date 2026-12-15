import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/team/admin_executive_details_screen.dart';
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
                AdminStatCard(
                  icon: Icons.hourglass_top_rounded,
                  label: adminText(context, ar: 'واقف عند الإدارة التنفيذية', en: 'Waiting at executives'),
                  value: '${data.summary.integer('pendingTotal')}',
                  color: AppColors.warning,
                  note: adminText(context,
                      ar: 'متأخر +24 ساعة: ${data.summary.integer('pendingOver24h')}',
                      en: 'Late 24h+: ${data.summary.integer('pendingOver24h')}'),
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
                    adminText(context,
                        ar: 'قرر في ${e.integer('escalationsDecided30Days')} تصعيد آخر 30 يوم',
                        en: 'Decided ${e.integer('escalationsDecided30Days')} escalations in 30 days'),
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
                    AdminExecutiveDetailsScreen(api: _api, id: e.integer('id')),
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
