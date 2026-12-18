import 'package:flutter/material.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/deal_review_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_parts.dart' show SupervisorWalletOwner;
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:dio/dio.dart' show DioException;
import 'package:barwah_app/features/products/data/datasources/product_supervisor_audit_api_data_source.dart';

import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/features/products/domain/entities/product_report.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_report_cubit.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_report_state.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/presentation/screens/product_reports_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_audit_screen.dart';
import 'package:barwah_app/features/products/presentation/screens/product_supervisor_chats_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_supervisor_wallet_screen.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/widgets/supervisor_scope_card.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

class ProductSupervisorProfileScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final List<Widget> additionalOperations;
  final String auditActionKeyPrefix;
  final bool showGenericComplaintsShortcut;
  final String conversationsAccountId;

  const ProductSupervisorProfileScreen({
    super.key,
    required this.onLogout,
    this.additionalOperations = const [],
    this.auditActionKeyPrefix = '',
    this.showGenericComplaintsShortcut = true,
    this.conversationsAccountId = 'products',
  });

  @override
  State<ProductSupervisorProfileScreen> createState() =>
      _ProductSupervisorProfileScreenState();
}

class _ProductSupervisorProfileScreenState
    extends State<ProductSupervisorProfileScreen> {
  // بيانات حقيقية من السيرفر (تقرير آخر 30 يوم).
  bool get _remote => AuthSession.isSignedIn;
  ProductReport? _report;
  ProductReportCubit? _reportCubit;
  bool _reportLoading = false;

  // آخر إجراءات المشرف نفسه من السجل الرقابي.
  List<ProductSupervisorAuditEntry> _myActivity = const [];
  bool _activityLoading = false;
  bool _activityFailed = false;
  bool get _isWasalny => widget.auditActionKeyPrefix.startsWith('wasalny_');
  bool get _showActivity =>
      _remote && (widget.auditActionKeyPrefix.isEmpty || _isWasalny);

  // مؤشرات مشرف وصلني من السيرفر (profile-overview).
  Map<String, dynamic>? _usedOverview;

  // آخر تغيير لكلمة المرور (من إعدادات الحساب).
  String? _passwordChangedText;
  bool _reportFailed = false;

  // الرصيد الحقيقي من api/Wallet/Summary (null = لسه بيحمّل أو فشل).
  double? _walletBalance;

  // صلاحياتي كما حددها المدير التنفيذي (GET SupervisorForAd/my-access).
  Map<String, dynamic>? _access;
  bool _accessFailed = false;

  @override
  void initState() {
    super.initState();
    if (_remote) {
      if (_isWasalny) {
        _loadUsedOverview();
      } else {
        _reportCubit = sl<ProductReportCubit>();
        _loadReport();
      }
      if (_showActivity) _loadMyActivity();
      _loadPasswordInfo();
      _loadWalletBalance();
      _loadAccess();
    }
  }

  Future<void> _loadWalletBalance() async {
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.walletSummary);
      final body = response.data;
      final data = body is Map && body['data'] is Map ? body['data'] : body;
      final balance = data is Map ? data['balance'] : null;
      if (balance is num && mounted) {
        setState(() => _walletBalance = balance.toDouble());
      }
    } on Object catch (error) {
      debugPrint('Supervisor wallet summary unavailable: $error');
    }
  }

  String get _walletBalanceText {
    final value = _walletBalance;
    if (value == null) return 'عرض المحفظة';
    return '${NumberFormat.decimalPattern('en').format(value.round())} ج.م';
  }

  @override
  void dispose() {
    _reportCubit?.close();
    super.dispose();
  }

  Future<void> _loadPasswordInfo() async {
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.accountSettings);
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final text = data is Map ? data['lastPasswordChangeText'] : null;
      if (text is String && mounted) setState(() => _passwordChangedText = text);
    } on Object {
      // معلومة ثانوية: لو فشلت منعرضهاش.
    }
  }

  Future<void> _changePassword() async {
    final ar = AppLocalizations.of(context)!.localeName.startsWith('ar');
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    String? error;
    var saving = false;
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> submit() async {
            if (current.text.isEmpty || next.text.isEmpty) {
              setDialogState(() => error = ar ? 'املأ كل الحقول' : 'Fill all fields');
              return;
            }
            if (next.text != confirm.text) {
              setDialogState(() => error = ar ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match');
              return;
            }
            if (next.text == current.text) {
              setDialogState(() => error = ar
                  ? 'كلمة المرور الجديدة يجب أن تختلف عن الحالية'
                  : 'New password must differ from the current one');
              return;
            }
            setDialogState(() {
              saving = true;
              error = null;
            });
            try {
              await sl<ApiConsumer>(instanceName: 'berwah').post<Object>(
                ApiEndpoints.accountChangePassword,
                data: {
                  'currentPassword': current.text,
                  'newPassword': next.text,
                  'confirmPassword': confirm.text,
                },
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } on DioException catch (e) {
              final data = e.response?.data;
              final message = data is Map ? '${data['message'] ?? ''}' : '';
              setDialogState(() {
                saving = false;
                error = message.isEmpty
                    ? (ar ? 'تعذر تغيير كلمة المرور' : 'Could not change the password')
                    : message;
              });
            }
          }

          return AlertDialog(
            title: Text(ar ? 'تغيير كلمة المرور' : 'Change password'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: current,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: ar ? 'كلمة المرور الحالية' : 'Current password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: next,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: ar ? 'كلمة المرور الجديدة' : 'New password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirm,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: ar ? 'تأكيد كلمة المرور' : 'Confirm password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!,
                        style: TextStyle(color: AppColors.danger, fontSize: 12)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext, false),
                child: Text(ar ? 'إلغاء' : 'Cancel'),
              ),
              FilledButton(
                onPressed: saving ? null : submit,
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(ar ? 'حفظ' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ar ? 'تم تغيير كلمة المرور' : 'Password changed')),
      );
      _loadPasswordInfo();
    }
  }


  Future<void> _loadMyActivity() async {
    setState(() {
      _activityLoading = true;
      _activityFailed = false;
    });
    try {
      final entries = await ProductSupervisorAuditApiDataSource.fetch(
        sl<ApiConsumer>(instanceName: 'berwah'),
        mine: true,
        pageSize: 5,
        path: _isWasalny ? ApiEndpoints.usedAuditLog : ApiEndpoints.adAuditLog,
      );
      if (!mounted) return;
      setState(() {
        _myActivity = entries;
        _activityLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _activityLoading = false;
        _activityFailed = true;
      });
    }
  }

  Future<void> _loadUsedOverview() async {
    setState(() {
      _reportLoading = true;
      _reportFailed = false;
    });
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.usedProfileOverview);
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map<String, dynamic>) throw const FormatException('overview');
      if (!mounted) return;
      setState(() {
        _usedOverview = data;
        _reportLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _reportLoading = false;
        _reportFailed = true;
      });
    }
  }

  Widget _buildUsedMetrics() {
    final o = _usedOverview;
    if (o == null) {
      if (_reportLoading) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return TextButton.icon(
        onPressed: _loadUsedOverview,
        icon: const MotionIcon(Icons.refresh),
        label: Text(_reportFailed
            ? 'تعذر تحميل المؤشرات، اضغط للمحاولة'
            : 'تحميل المؤشرات'),
      );
    }
    int n(String k) => (o[k] as num?)?.toInt() ?? 0;
    final avg = (o['averageMinutes'] as num?)?.toDouble();
    final rate = (o['approvalRate'] as num?)?.toDouble() ?? 0;
    final real = [
      _ProfileMetric(
        title: 'إعلانات تمت مراجعتها',
        value: '${n('reviewedLast30')}',
        detail: 'آخر 30 يومًا • الإجمالي ${n('reviewedTotal')}',
        icon: Icons.verified_outlined,
        color: AppColors.info,
      ),
      _ProfileMetric(
        title: 'نسبة القبول',
        value: '${rate.toStringAsFixed(1)}%',
        detail: '${n('approved')} معتمد • ${n('rejected')} مرفوض',
        icon: Icons.handshake_outlined,
        color: AppColors.info,
      ),
      _ProfileMetric(
        title: 'طلبات وصلني',
        value: '${n('requestsDecided')}',
        detail: 'قيد المراجعة الآن: ${n('pendingRequests')}',
        icon: Icons.local_shipping_outlined,
        color: AppColors.infoDark,
      ),
      _ProfileMetric(
        title: 'متوسط وقت مراجعتك',
        value: _averageValue(avg),
        unit: _averageUnit(avg),
        detail: avg == null
            ? 'بيتحسب من فتحك للعنصر لحد قرارك'
            : 'من فتحك للعنصر لحد قرارك (${n('measuredDecisions')} قرار)',
        icon: Icons.bolt,
        color: AppColors.info,
      ),
      _ProfileMetric(
        title: 'بانتظار المراجعة الآن',
        value: '${n('pending')}',
        detail: 'إعلانات مستعملة في الطابور',
        icon: Icons.hourglass_bottom_outlined,
        color: AppColors.infoDark,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final m in real)
              SizedBox(width: width, height: 118, child: _buildMetricCard(m)),
          ],
        );
      },
    );
  }

  Future<void> _loadReport() async {
    final cubit = _reportCubit;
    if (cubit == null) return;
    setState(() {
      _reportLoading = true;
      _reportFailed = false;
    });
    await cubit.load('month');
    if (!mounted) return;
    final state = cubit.state;
    setState(() {
      _reportLoading = false;
      if (state is ProductReportLoaded) {
        _report = state.report;
      } else {
        _reportFailed = true;
      }
    });
  }

  String get _roleLabel => switch (AuthSession.backendRole) {
        'SupervisorUsed' => 'مشرف المنتجات',
        'Admin' => 'مدير النظام',
        'BossOfSupervisor' => 'المدير التنفيذي',
        _ => 'مشرف المنتجات',
      };


  void _openPage(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }


  Future<void> _refresh() async {
    if (!_remote) return;
    await Future.wait([
      if (_isWasalny) _loadUsedOverview() else _loadReport(),
      if (_showActivity) _loadMyActivity(),
      _loadWalletBalance(),
      _loadAccess(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        body: BrandRefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            children: [
              ScrollFx(child: _buildProfileCard()),
              const SupervisorScopeCard(margin: EdgeInsets.only(top: 14)),
              if (_remote) ...[
                const SizedBox(height: 14),
                ScrollFx(child: _buildAccessCard()),
                const SizedBox(height: 18),
                ScrollFx(
                  child: _buildSectionHeading(
                    'مؤشراتي',
                    Icons.analytics_outlined,
                    trailing: 'آخر 30 يوم',
                  ),
                ),
                const SizedBox(height: 8),
                ScrollFx(child: _buildMetrics()),
                const SizedBox(height: 14),
                ScrollFx(child: _buildWalletCard()),
                if (_showActivity) ...[
                  const SizedBox(height: 18),
                  ScrollFx(
                    child: _buildSectionHeading('نشاطي الأخير', Icons.history),
                  ),
                  const SizedBox(height: 8),
                  ScrollFx(child: _buildMyActivity(l10n)),
                ],
              ],
              const SizedBox(height: 18),
              ScrollFx(child: _buildLinksCard()),
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: _confirmLogout,
                  icon: const MotionIcon(Icons.logout, size: 19),
                  label: Text(isArabic ? 'تسجيل الخروج' : 'Log out'),
                  style: FilledButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    backgroundColor: AppColors.dangerBorder,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    final name = AuthSession.name.trim();
    final words = name.split(RegExp(r'\s+'))..removeWhere((w) => w.isEmpty);
    final initials = words.isEmpty
        ? '؟'
        : words.take(2).map((w) => w.characters.first).join(' ');
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryDark,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'حسابي' : name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (AuthSession.email.isNotEmpty)
                  Text(
                    AuthSession.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(height: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighlight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _roleLabel,
                    style: TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAccess() async {
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.adMyAccess);
      final body = response.data;
      final raw = body is Map ? body['data'] : null;
      if (raw is! Map) throw const FormatException('my-access');
      if (!mounted) return;
      setState(() {
        _access = Map<String, dynamic>.from(raw);
        _accessFailed = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _accessFailed = true);
    }
  }

  /// صلاحياتي كما حددها المدير التنفيذي، ظاهرة على طول بدل نافذة.
  Widget _buildAccessCard() {
    final data = _access;
    Widget body;
    if (data == null && _accessFailed) {
      body = TextButton.icon(
        onPressed: _loadAccess,
        icon: const MotionIcon(Icons.refresh),
        label: const Text('تعذر تحميل صلاحياتك، اضغط للمحاولة'),
      );
    } else if (data == null) {
      body = const Padding(
        padding: EdgeInsets.all(10),
        child: Center(child: CircularProgressIndicator()),
      );
    } else {
      final areas = '${data['areasText'] ?? ''}'.trim();
      final scope = areas.isNotEmpty
          ? areas
          : ['${data['governorate'] ?? ''}', '${data['city'] ?? ''}']
              .where((p) => p.trim().isNotEmpty && p != 'null')
              .join(' • ');
      body = Column(
        children: [
          _accessRow(
            _isWasalny
                ? 'مراجعة إعلانات المستعمل'
                : 'مراجعة الإعلانات (قبول / رفض / تعديل)',
            allowed: data['canReviewAds'] == true,
          ),
          const SizedBox(height: 6),
          _accessRow(
            'إخفاء وتعليق الإعلانات',
            allowed: data['canHideAds'] == true,
          ),
          if (scope.isNotEmpty) ...[
            const SizedBox(height: 6),
            _accessRow('نطاق الإشراف', value: scope),
          ],
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSectionHeading('صلاحياتي', Icons.verified_user_outlined),
          const SizedBox(height: 10),
          body,
        ],
      ),
    );
  }

  Widget _accessRow(String label, {bool? allowed, String? value}) {
    final text = value ?? (allowed! ? 'مسموح' : 'موقوف من ${SupervisorScope.targetAr}');
    final color = value != null
        ? AppColors.textSecondary
        : allowed!
            ? AppColors.successDark
            : AppColors.dangerDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: AppColors.ink, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetrics() {
    if (_isWasalny) return _buildUsedMetrics();
    if (_reportLoading && _report == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final r = _report;
    if (r == null) {
      return TextButton.icon(
        onPressed: _loadReport,
        icon: const MotionIcon(Icons.refresh),
        label: Text(_reportFailed
            ? 'تعذر تحميل المؤشرات، اضغط للمحاولة'
            : 'تحميل المؤشرات'),
      );
    }
    final real = [
      _ProfileMetric(
        title: 'إعلانات راجعتها',
        value: '${r.myDecided}',
        detail: 'من ${r.reviewed} في القسم كله',
        icon: Icons.verified_outlined,
        color: AppColors.info,
      ),
      _ProfileMetric(
        title: 'نسبة قبولك',
        value: '${r.myApprovalRate.toStringAsFixed(1)}%',
        detail: '${r.myApproved} معتمد من ${r.myDecided}',
        icon: Icons.handshake_outlined,
        color: AppColors.info,
      ),
      _ProfileMetric(
        title: 'إعلانات رفضتها',
        value: '${r.myRejected}',
        detail: r.mySuspended > 0 ? 'و${r.mySuspended} علّقتها' : 'آخر 30 يوم',
        icon: Icons.block_outlined,
        color: AppColors.infoDark,
      ),
      _ProfileMetric(
        title: 'متوسط وقت مراجعتك',
        value: _averageValue(r.myAverageMinutes),
        unit: _averageUnit(r.myAverageMinutes),
        detail: r.myAverageMinutes == null
            ? 'بيتحسب من فتحك للإعلان لحد قرارك'
            : 'من فتحك للإعلان لحد قرارك (${r.myMeasuredDecisions} قرار)',
        icon: Icons.bolt,
        color: AppColors.info,
      ),
      _ProfileMetric(
        title: 'في طابور القسم دلوقتي',
        value: '${r.pending}',
        detail: 'إعلانات جديدة مستنية مراجعة',
        icon: Icons.hourglass_bottom_outlined,
        color: AppColors.infoDark,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final m in real)
              SizedBox(width: width, height: 118, child: _buildMetricCard(m)),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard(_ProfileMetric metric) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: MotionIcon(metric.icon, size: 17, color: metric.color),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  metric.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountText(
                  metric.value,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (metric.unit != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    metric.unit!,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 9,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            metric.detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: metric.color, fontSize: 9),
          ),
        ],
      ),
    );
  }

  String _averageValue(double? minutes) {
    if (minutes == null) return '—';
    if (minutes >= 1440) return (minutes / 1440).toStringAsFixed(1);
    if (minutes >= 60) return (minutes / 60).toStringAsFixed(1);
    return minutes.round().toString();
  }

  String? _averageUnit(double? minutes) {
    if (minutes == null) return null;
    if (minutes >= 1440) return 'يوم';
    if (minutes >= 60) return 'ساعة';
    return 'دقيقة';
  }

  String _activityLabel(String key, AppLocalizations l10n) {
    final ar = l10n.localeName.startsWith('ar');
    String t(String a, String e) => ar ? a : e;
    return switch (key) {
      'product_approved' => t('اعتماد إعلان', 'Ad approved'),
      'product_rejected' => t('رفض إعلان', 'Ad rejected'),
      'product_suspended' => t('تعليق إعلان', 'Ad suspended'),
      'product_returned' => t('إعادة إعلان للمراجعة', 'Ad returned to review'),
      'promotion_approved' => t('قبول باقة ترويج', 'Promotion approved'),
      'promotion_rejected' => t('رفض باقة ترويج', 'Promotion rejected'),
      'promotion_suspended' => t('تعليق باقة ترويج', 'Promotion suspended'),
      'complaint_closed' => t('إغلاق شكوى', 'Complaint closed'),
      'wallet_withdrawal_requested' =>
        t('طلب سحب من المحفظة', 'Withdrawal requested'),
      'profile_field_availability_changed' =>
        t('تغيير إتاحة الحقول', 'Field availability changed'),
      'profile_urgent_notifications_changed' =>
        t('تغيير إشعارات الطوارئ', 'Urgent notifications changed'),
      _ => t('إجراء', 'Action'),
    };
  }

  Widget _buildMyActivity(AppLocalizations l10n) {
    final ar = l10n.localeName.startsWith('ar');
    Widget body;
    if (_activityLoading && _myActivity.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_activityFailed && _myActivity.isEmpty) {
      body = TextButton.icon(
        onPressed: _loadMyActivity,
        icon: const MotionIcon(Icons.refresh),
        label: Text(ar ? 'تعذر تحميل النشاط، اضغط للمحاولة' : 'Could not load activity, tap to retry'),
      );
    } else if (_myActivity.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          ar ? 'لا توجد إجراءات مسجلة لك بعد.' : 'No recorded actions yet.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      );
    } else {
      body = Column(
        children: [
          for (final e in _myActivity)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MotionIcon(Icons.circle, size: 7, color: AppColors.info),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _activityLabel(e.actionKey, l10n),
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (e.subject.isNotEmpty)
                          Text(
                            e.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    DateFormat('MM/dd HH:mm').format(e.occurredAt.toLocal()),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 9),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              // مشرف وصلني: سجله هو بس من السيرفر.
              onPressed: () => _openPage(ProductSupervisorAuditScreen(
                actionKeyPrefix: _isWasalny ? 'used_' : null,
              )),
              child: Text(
                ar ? 'عرض السجل كامل' : 'View full log',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildWalletCard() {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ServicesSupervisorWalletScreen(
                owner: widget.auditActionKeyPrefix.startsWith('wasalny_')
                    ? SupervisorWalletOwner.wasalny
                    : SupervisorWalletOwner.product,
              ),
            ),
          );
          // بعد طلب سحب الرصيد بيتغير.
          if (mounted) _loadWalletBalance();
        },
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: _cardDecoration(),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.infoLight,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: MotionIcon(
                  Icons.account_balance_wallet_outlined,
                  color: AppColors.info,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'رصيد المحفظة',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _walletBalanceText,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'اضغط لفتح المحفظة والسحب',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              MotionIcon(Icons.arrow_forward_ios,
                  size: 15, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildLinksCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          _operationLink(
            icon: Icons.history,
            title: 'سجل القرارات',
            subtitle: 'كل قراراتك السابقة وأسبابها',
            onTap: () => _openPage(
              ProductSupervisorAuditScreen(
                actionKeyPrefix: _isWasalny ? 'used_' : null,
              ),
            ),
          ),
          // مشرف المنتجات: التقارير هنا (مشرف وصلني بيبعت زرار تقاريره).
          if (widget.showGenericComplaintsShortcut)
            _operationLink(
              icon: Icons.bar_chart_outlined,
              title: 'التقارير',
              subtitle: 'أداؤك وأداء القسم حسب الفترة وتصدير البيانات',
              onTap: () => _openPage(Scaffold(
                backgroundColor: AppColors.scaffold,
                appBar: AppBar(
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.ink,
                  title: const Text('التقارير'),
                ),
                body: const ProductReportsScreen(),
              )),
            ),
          _operationLink(
            icon: Icons.photo_camera_outlined,
            title: 'مراجعة البيع بين المستخدمين',
            subtitle: 'صور البائع والمشتري لطلبات منطقتك',
            onTap: () => _openPage(const DealReviewScreen()),
          ),
          ...widget.additionalOperations,
          _operationLink(
            icon: Icons.chat_outlined,
            title: 'المحادثات والدعم',
            subtitle: 'المشرف المالي والمدير التنفيذي وفريق الدعم التقني',
            onTap: () => _openPage(ProductSupervisorChatsScreen(
              accountId: widget.conversationsAccountId,
            )),
          ),
          if (_remote)
            _operationLink(
              icon: Icons.lock_reset,
              title: 'تغيير كلمة المرور',
              subtitle: _passwordChangedText ?? 'غيّر كلمة المرور بتاعتك',
              onTap: _changePassword,
            ),
        ],
      ),
    );
  }

  Widget _operationLink({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              _operationIcon(icon, AppColors.info),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MotionIcon(Icons.chevron_right,
                  size: 20, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _operationIcon(IconData icon, Color color) {
    return Container(
      width: 35,
      height: 35,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        shape: BoxShape.circle,
      ),
      child: MotionIcon(icon, color: color, size: 18),
    );
  }

  Widget _buildSectionHeading(
    String title,
    IconData icon, {
    String? trailing,
  }) {
    return Row(
      children: [
        MotionIcon(icon, size: 17, color: AppColors.info),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 8,
            ),
          ),
      ],
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      );

  /// صلاحياتي الحقيقية كما حددها المدير التنفيذي (`GET my-access`).
  Future<void> _confirmLogout() async {
    final l10n = AppLocalizations.of(context)!;
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.logoutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: Text(l10n.logoutConfirm),
          ),
        ],
      ),
    );
    if (shouldLogout == true && mounted) widget.onLogout();
  }
}

class _ProfileMetric {
  final String title;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;
  final String? unit;

  const _ProfileMetric({
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.color,
    this.unit,
  });
}
