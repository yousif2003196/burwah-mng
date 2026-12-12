import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// Values of the backend `AppOperationalState` enum.
const _running = 1;
const _maintenance = 2;
const _stopped = 3;

/// Control of both apps (GET / PUT `api/Admin/control`): the user app and the
/// management app each have their own state (running / temporary pause /
/// full stop) with a message and an expected return time; the user app also
/// has a partial stop per section, payment switches and the forced update.
/// The server enforces it (`AppControlGate`); the general admin is never
/// affected.
class PuseControlScreen extends StatefulWidget {
  const PuseControlScreen({super.key});

  @override
  State<PuseControlScreen> createState() => _PuseControlScreenState();
}

class _PuseControlScreenState extends State<PuseControlScreen>
    with AutomaticKeepAliveClientMixin<PuseControlScreen> {
  static const _path = 'api/Admin/control';

  OpsApi get _api => sl<OpsApi>();

  Map<String, dynamic>? _data;
  String? _error;
  bool _saving = false;
  int _app = 0; // 0 = user app, 1 = management app

  final _userMessage = TextEditingController();
  final _managementMessage = TextEditingController();
  final _version = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _userMessage.dispose();
    _managementMessage.dispose();
    _version.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final result = await OpsApi.guard(() async {
      // The endpoint answers the DTO itself (no {status, data} envelope).
      final response = await _api.apiConsumer.get<Object?>(_path);
      final body = response.data;
      return asJson(body is Map && body['data'] is Map ? body['data'] : body);
    });
    if (!mounted) return;
    result.fold(
      (failure) => setState(() => _error = failure.message),
      (data) => setState(() {
        _data = Map.of(data);
        _userMessage.text = data.str('maintenanceMessage');
        _managementMessage.text = data.str('managementMessage');
        _version.text = data.str('minimumSupportedVersion', '2.4.0');
      }),
    );
  }

  bool _flag(String key) => _data?.flag(key, true) ?? true;
  void _set(String key, Object? value) => setState(() => _data![key] = value);

  Future<void> _save() async {
    final data = _data;
    if (data == null || _saving) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(adminText(dialogContext, ar: 'حفظ ونشر الإعدادات', en: 'Save and publish')),
        content: Text(adminText(dialogContext,
            ar: 'التغيير بيتطبق خلال ثواني على كل مستخدمين التطبيق المختار. متأكد؟',
            en: 'The change applies within seconds to every user of the chosen app. Sure?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(adminText(dialogContext, ar: 'تأكيد', en: 'Confirm')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final body = Map<String, dynamic>.of(data)
      ..['maintenanceMessage'] = _userMessage.text.trim()
      ..['managementMessage'] = _managementMessage.text.trim()
      ..['minimumSupportedVersion'] = _version.text.trim();
    final result = await OpsApi.guard(() => _api.put(_path, body));
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => AppSnackBar.showError(context, failure.message),
      (r) {
        AppSnackBar.showSuccess(
          context,
          r.message.isNotEmpty ? r.message : adminText(context, ar: 'اتحفظ', en: 'Saved'),
        );
        _load();
      },
    );
  }

  Future<void> _pickResume(String key) async {
    final now = DateTime.now();
    final current = _data?.date(key)?.toLocal();
    final day = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? now.add(const Duration(hours: 1))),
    );
    if (time == null) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    _set(key, at.toUtc().toIso8601String());
  }

  String _fmt(DateTime d) {
    final l = d.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${l.year}/${two(l.month)}/${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final data = _data;
    if (data == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _load,
                    child: Text(adminText(context, ar: 'إعادة المحاولة', en: 'Retry')),
                  ),
                ],
              ),
      );
    }
    final user = _app == 0;
    final stateKey = user ? 'operationalState' : 'managementState';
    final resumeKey = user ? 'resumeAt' : 'managementResumeAt';
    final state = data.integer(stateKey, _running);
    final resume = data.date(resumeKey);

    final options = <(int, IconData, Bi, Bi, Color)>[
      (_running, Icons.power_settings_new_rounded, (ar: 'يعمل', en: 'Running'), (ar: 'التطبيق متاح للكل', en: 'Available to everyone'), AppColors.success),
      (_maintenance, Icons.build_circle_outlined, (ar: 'إيقاف مؤقت (صيانة)', en: 'Temporary pause'), (ar: 'رسالة صيانة ووقت رجوع متوقع', en: 'Maintenance notice and return time'), AppColors.warning),
      (_stopped, Icons.block_rounded, (ar: 'إيقاف كلي', en: 'Full stop'), (ar: 'تجميد التطبيق بالكامل لحد ما تشغّله', en: 'Freeze the app until you turn it on'), AppColors.danger),
    ];
    final sections = <(String, IconData, Bi)>[
      ('productsSectionEnabled', Icons.inventory_2_outlined, (ar: 'المنتجات الجديدة', en: 'New products')),
      ('usedSectionEnabled', Icons.recycling_outlined, (ar: 'المستعمل', en: 'Used items')),
      ('servicesSectionEnabled', Icons.home_repair_service_outlined, (ar: 'الخدمات', en: 'Services')),
      ('wasalnySectionEnabled', Icons.local_taxi_outlined, (ar: 'وصلني ومشاوير المطار', en: 'Wasalny and airport trips')),
      ('deliverySectionEnabled', Icons.delivery_dining_outlined, (ar: 'التوصيل والمناديب', en: 'Delivery and couriers')),
      ('restaurantsSectionEnabled', Icons.restaurant_outlined, (ar: 'المطاعم', en: 'Restaurants')),
      ('grocerySectionEnabled', Icons.local_grocery_store_outlined, (ar: 'البقالة', en: 'Grocery')),
    ];
    final payments = <(String, IconData, Bi)>[
      ('cardPaymentEnabled', Icons.credit_card_outlined, (ar: 'الدفع بالبطاقة', en: 'Card payment')),
      ('cashOnDeliveryEnabled', Icons.payments_outlined, (ar: 'الدفع عند الاستلام', en: 'Cash on delivery')),
      ('walletPaymentEnabled', Icons.account_balance_wallet_outlined, (ar: 'الدفع بالمحفظة', en: 'Wallet payment')),
    ];

    Widget switches(List<(String, IconData, Bi)> items) => AdminCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                SwitchListTile(
                  dense: true,
                  value: _flag(items[i].$1),
                  activeThumbColor: AppColors.success,
                  onChanged: (v) => _set(items[i].$1, v),
                  secondary: MotionIcon(items[i].$2, color: AppColors.ink, size: 20),
                  title: Text(items[i].$3.of(context),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
                if (i < items.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        );

    final stoppedSections = sections.where((s) => !_flag(s.$1)).length;

    return RefreshIndicator(
      onRefresh: _load,
      child: AdminPage(
        children: [
          AdminHeroCard(
            badge: adminText(context, ar: 'تطبيق المستخدم', en: 'User app'),
            title: adminText(context,
                ar: '${data.integer('activeUsersTotal')} مستخدم نشط',
                en: '${data.integer('activeUsersTotal')} active users'),
            subtitle: adminText(context,
                ar: 'عملاء ${data.integer('activeCustomersCount')} • تجار ${data.integer('activeMerchantsCount')} • مناديب ${data.integer('activeDriversCount')}',
                en: 'Customers ${data.integer('activeCustomersCount')} • Merchants ${data.integer('activeMerchantsCount')} • Couriers ${data.integer('activeDriversCount')}'),
            icon: Icons.podcasts_rounded,
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, icon: const Icon(Icons.smartphone_outlined), label: Text(adminText(context, ar: 'تطبيق المستخدم', en: 'User app'))),
              ButtonSegment(value: 1, icon: const Icon(Icons.admin_panel_settings_outlined), label: Text(adminText(context, ar: 'تطبيق الإدارة', en: 'Management app'))),
            ],
            selected: {_app},
            onSelectionChanged: (s) => setState(() => _app = s.first),
          ),
          AdminSectionTitle(
            icon: Icons.power_settings_new_rounded,
            title: adminText(context, ar: 'حالة التطبيق', en: 'App status'),
            trailing: user
                ? null
                : adminText(context, ar: 'إنت مش بتتأثر', en: 'You are not affected'),
          ),
          for (final o in options) ...[
            AdminCard(
              onTap: () => _set(stateKey, o.$1),
              borderColor: o.$1 == state ? o.$5 : AppColors.cardBorder,
              child: Row(
                children: [
                  MotionIcon(o.$2, color: o.$5),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(o.$3.of(context),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        Text(o.$4.of(context),
                            style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  MotionIcon(
                    o.$1 == state ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: o.$1 == state ? o.$5 : AppColors.textMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (state != _running)
            AdminCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: user ? _userMessage : _managementMessage,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: adminText(context, ar: 'الرسالة اللي هتظهر', en: 'Message shown'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _pickResume(resumeKey),
                    icon: const Icon(Icons.schedule_rounded),
                    label: Text(resume == null
                        ? adminText(context, ar: 'وقت الرجوع المتوقع (اختياري)', en: 'Expected return (optional)')
                        : adminText(context, ar: 'راجع: ${_fmt(resume)}', en: 'Back at: ${_fmt(resume)}')),
                  ),
                  if (resume != null)
                    TextButton(
                      onPressed: () => _set(resumeKey, null),
                      child: Text(adminText(context, ar: 'شيل وقت الرجوع', en: 'Clear return time')),
                    ),
                ],
              ),
            ),
          if (user) ...[
            AdminSectionTitle(
              icon: Icons.tune_rounded,
              title: adminText(context, ar: 'إيقاف جزئي للأقسام', en: 'Partial stop by section'),
              trailing: stoppedSections == 0
                  ? adminText(context, ar: 'كله شغال', en: 'All on')
                  : adminText(context, ar: '$stoppedSections موقوف', en: '$stoppedSections off'),
            ),
            switches(sections),
            AdminSectionTitle(
              icon: Icons.payments_outlined,
              title: adminText(context, ar: 'طرق الدفع', en: 'Payment methods'),
            ),
            switches(payments),
            AdminSectionTitle(
              icon: Icons.system_update_outlined,
              title: adminText(context, ar: 'التحديث الإجباري', en: 'Forced update'),
            ),
            AdminCard(
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: data.flag('forceUpdateEnabled'),
                    activeThumbColor: AppColors.danger,
                    onChanged: (v) => _set('forceUpdateEnabled', v),
                    title: Text(
                      adminText(context, ar: 'إجبار المستخدمين على التحديث', en: 'Force users to update'),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _version,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: adminText(context, ar: 'أدنى إصدار مسموح', en: 'Minimum allowed version'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: AdminPrimaryButton(
              label: _saving
                  ? adminText(context, ar: 'جاري الحفظ...', en: 'Saving...')
                  : adminText(context, ar: 'حفظ ونشر', en: 'Save & publish'),
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }
}
