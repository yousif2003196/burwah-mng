import 'package:flutter/material.dart';

import 'package:barwah_app/core/localization/app_locale_controller.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/theme/app_theme_switcher.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/change_password_dialog.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_server_escalations_screen.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_complaints_entry.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_parts.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervisor_account/supervisor_account_identity.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervisor_account/supervisor_account_parts.dart';
import 'package:barwah_app/core/widgets/supervisor_scope_card.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// The merchants supervisor account (real account): all data from the server.
class MerchantSupervisorAccountScreen extends StatefulWidget {
  const MerchantSupervisorAccountScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<MerchantSupervisorAccountScreen> createState() => _MerchantSupervisorAccountScreenState();
}

class _MerchantSupervisorAccountScreenState extends State<MerchantSupervisorAccountScreen> {

  Map<String, dynamic>? _me;
  double? _balance;
  double? _dues;
  bool _loading = true;
  String? _error;
  bool _savingPush = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await MerchantsApi.me();
      Map<String, dynamic>? wallet;
      try {
        final r = await supervisorAccountApi.get<Object>(ApiEndpoints.walletSummary);
        if (r.data is Map) wallet = Map<String, dynamic>.from(r.data as Map);
      } on Object catch (error) {
        debugPrint('Merchant supervisor wallet unavailable: $error');
      }
      if (!mounted) return;
      setState(() {
        _me = me;
        _balance = (wallet?['balance'] as num?)?.toDouble();
        _dues = (wallet?['totalDues'] as num?)?.toDouble();
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = MerchantsApi.messageOf(error);
      });
    }
  }

  String? _s(String key) {
    final t = '${_me?[key] ?? ''}'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  String _n(String key) {
    final v = _me?[key];
    return v is num ? (v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1)) : '—';
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _togglePush(bool value) async {
    if (_savingPush) return;
    final previous = _me;
    setState(() {
      _savingPush = true;
      _me = {...?_me, 'pushNotificationsEnabled': value};
    });
    try {
      await supervisorAccountApi.dio.patch<Object>(ApiEndpoints.accountUpdatePreferences, data: {'pushNotificationsEnabled': value});
      if (mounted) _toast(value ? 'الإشعارات اتفعّلت' : 'الإشعارات اتوقفت');
    } on Object {
      if (!mounted) return;
      setState(() => _me = previous);
      _toast('تعذر تحديث الإشعارات، حاول تاني');
    }
    if (mounted) setState(() => _savingPush = false);
  }

  Future<void> _showMyAccess() async {
    Map<String, dynamic>? data;
    String? error;
    // لو بيانات الحساب (me) فيها الصلاحيات نستخدمها؛ وإلا نسأل السيرفر.
    final fromMe = _me?['permissions'] is Map
        ? Map<String, dynamic>.from(_me!['permissions'] as Map)
        : (_me != null && (_me!.containsKey('canReviewAds') || _me!.containsKey('canHideAds')))
            ? _me
            : null;
    if (fromMe != null) {
      data = fromMe;
    } else {
      try {
        final r = await supervisorAccountApi.get<Object>(ApiEndpoints.adMyAccess);
        final body = r.data;
        if (body is Map && body['data'] is Map) data = Map<String, dynamic>.from(body['data'] as Map);
      } on Object catch (e) {
        error = MerchantsApi.messageOf(e) == 'تعذر تنفيذ العملية، حاول مرة أخرى'
            ? 'تعذر تحميل صلاحياتك. حاول تاني.'
            : MerchantsApi.messageOf(e);
      }
    }
    if (!mounted) return;
    Widget line(bool allowed, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Icon(allowed ? Icons.check_circle_outline : Icons.block,
                size: 18, color: allowed ? AppColors.successDark : AppColors.dangerDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text('$text: ${allowed ? 'مسموح' : 'موقوف من المدير التنفيذي'}',
                  style: TextStyle(fontSize: 13, color: AppColors.ink)),
            ),
          ]),
        );
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('صلاحياتي', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 10),
                if (error != null)
                  Text(error, style: TextStyle(color: AppColors.dangerDark))
                else if (data != null) ...[
                  line(data['canReviewAds'] != false, 'مراجعة التجار (قبول/رفض/طلب بيانات) والعمولة'),
                  line(data['canHideAds'] != false, 'إيقاف التجار وإخفاء المنتجات'),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAccountInfo() {
    String t(String key) => _s(key) ?? '—';
    final rows = <(IconData, String, String)>[
      (Icons.person_outline, 'الاسم', t('fullName')),
      (Icons.tag, 'كود الحساب', t('code')),
      (Icons.phone_outlined, 'الموبايل', t('phone')),
      (Icons.alternate_email, 'البريد الإلكتروني', t('email')),
      (Icons.place_outlined, 'المنطقة', t('region')),
      (Icons.task_alt, 'كل قراراتي على التجار', _n('decisionsTotal')),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بيانات الحساب', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 4),
                Text('للعرض بس — لو فيه تعديل كلّم المدير التنفيذي.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Icon(r.$1, size: 18, color: AppColors.textSecondary),
                      const SizedBox(width: 10),
                      Text(r.$2, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      const Spacer(),
                      Flexible(
                        child: Text(r.$3,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تسجيل الخروج'),
          content: const Text('متأكد إنك عاوز تخرج من الحساب؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('خروج')),
          ],
        ),
      ),
    );
    if (ok == true && mounted) widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        body: BrandRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // المسافة السفلية علشان زرار الخروج ميستخباش ورا الشريط السفلي.
            padding: EdgeInsets.fromLTRB(16, 12, 16, 120 + MediaQuery.paddingOf(context).bottom),
            children: [
              if (_loading)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
              else if (_error != null) ...[
                const SizedBox(height: 40),
                Icon(Icons.cloud_off_outlined, size: 42, color: AppColors.textMuted),
                const SizedBox(height: 10),
                Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                Center(
                  child: FilledButton(
                    onPressed: () {
                      setState(() {
                        _loading = true;
                        _error = null;
                      });
                      _load();
                    },
                    child: const Text('إعادة المحاولة'),
                  ),
                ),
                const SizedBox(height: 24),
                // حتى لو بيانات الحساب ماتحملتش، لازم المشرف يقدر يخرج.
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _confirmLogout,
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('تسجيل الخروج'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ] else ...[
                ScrollFx(child: SupervisorAccountIdentity(s: _s, me: _me, hostContext: context)),
                const SupervisorScopeCard(margin: EdgeInsets.only(top: 14)),
                const SizedBox(height: 14),
                ScrollFx(child: SupervisorAccountMetrics(me: _me, n: _n, hostContext: context)),
                const SizedBox(height: 14),
                ScrollFx(child: _wallet()),
                const SizedBox(height: 18),
                Text('الإدارة', style: TextStyle(color: AppColors.ink, fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ScrollFx(child: _management()),
                const SizedBox(height: 14),
                const ScrollFx(child: MerchantComplaintsEntry()),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _confirmLogout,
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('تسجيل الخروج'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _wallet() {
    Widget amount(String label, double? v) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: AppColors.cardBorder, fontSize: 10)),
                const SizedBox(height: 4),
                Text('${supervisorAccountMoney(v)} ج.م',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: AppColors.blueFill,
        border: AppColors.blueEdge,
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          Row(children: [
            const Expanded(
              child: Text('محفظتي', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Icon(Icons.account_balance_wallet_outlined, color: AppColors.infoBorder, size: 24),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            amount('الرصيد المتاح', _balance),
            const SizedBox(width: 8),
            amount('مستحقات معلّقة', _dues),
          ]),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const ServicesSupervisorWalletScreen(owner: SupervisorWalletOwner.merchant),
                ));
                if (mounted) await _load();
              },
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('فتح المحفظة والسحب'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                backgroundColor: AppColors.infoBorder,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _management() {
    final push = _me?['pushNotificationsEnabled'] != false;
    const divider = Divider(height: 1, indent: 14, endIndent: 14);
    return Container(
      decoration: supervisorAccountCard,
      child: Column(
        children: [
          supervisorAccountRow(Icons.manage_accounts_outlined, 'بيانات الحساب', 'بياناتك كما على السيرفر (عرض فقط)', _showAccountInfo),
          divider,
          supervisorAccountRow(Icons.admin_panel_settings_outlined, 'صلاحياتي', 'الصلاحيات اللي حددها لك المدير التنفيذي', _showMyAccess),
          divider,
          supervisorAccountRow(
            push ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
            'الإشعارات',
            push ? 'مفعّلة: بيوصلك إشعار بالتجار الجداد والسحوبات وقرارات الرئيس' : 'متوقفة: مش هيوصلك إشعارات على الموبايل',
            () => _togglePush(!push),
            trailing: _savingPush
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Switch.adaptive(value: push, onChanged: _togglePush),
          ),
          divider,
          supervisorAccountRow(Icons.campaign_outlined, 'تصعيداتي للمدير التنفيذي', 'المشاكل اللي صعّدتها وقرار الرئيس عليها',
              () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const MerchantServerEscalationsScreen()),
                  )),
          divider,
          supervisorAccountRow(Icons.lock_outline, 'تغيير كلمة المرور', 'غيّر كلمة مرور حسابك', () async {
            final changed = await showChangePasswordDialog(context, arabic: true);
            if (changed && mounted) _toast('تم تغيير كلمة المرور');
          }),
          divider,
          supervisorAccountRow(Icons.translate, 'اللغة', 'عربي / English', AppLocaleController.instance.toggle),
          divider,
          supervisorAccountRow(Icons.palette_outlined, 'المظهر', 'فاتح / داكن', () => showAppThemeSheet(context)),
        ],
      ),
    );
  }
}
