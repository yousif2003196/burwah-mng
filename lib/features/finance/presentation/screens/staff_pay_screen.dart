import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';
import 'package:barwah_app/features/finance/presentation/widgets/finance_gate_badge.dart';

ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

String _serverMessage(Object error, String fallback) {
  if (error is DioException) {
    final body = error.response?.data;
    final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    if (message.isNotEmpty) return message;
  }
  return fallback;
}

double? _dbl(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

String _num(Object? v) {
  final d = _dbl(v) ?? 0;
  final s = d == d.truncateToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(2);
  return s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
}

/// مرتبات ونسب الموظفين (`api/StaffPay`): المشرف المالي بيحدد لكل مشرف ومدير حركة والمدير التنفيذي
/// (كل واحد لوحده) مرتب شهري، ونسبة من عمولة التطبيق على كل بيعة هو مسئول عنها.
/// أي تعديل بيستنى موافقة الأدمن العام (FinanceGate).
class StaffPayScreen extends StatefulWidget {
  const StaffPayScreen({super.key});

  @override
  State<StaffPayScreen> createState() => _StaffPayScreenState();
}

class _StaffPayScreenState extends State<StaffPayScreen> {
  static const _types = <(String, String)>[
    ('', 'الكل'),
    ('executive_director', 'المدير التنفيذي'),
    ('traffic_manager', 'مديرين الحركة'),
    ('merchants', 'التجار'),
    ('products', 'المنتجات الجديدة'),
    ('used', 'المستعمل ووصلني'),
    ('services', 'الخدمات'),
    ('couriers', 'المناديب'),
  ];

  final _search = TextEditingController();
  List<Map<String, dynamic>> _staff = [];
  double _totalSalaries = 0;
  int _withoutSalary = 0;
  bool _loading = true;
  String? _error;
  String _type = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.get<Object>(ApiEndpoints.staffPay, queryParameters: {
        if (_type.isNotEmpty) 'type': _type,
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
      });
      final body = r.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map) throw const FormatException('bad staff pay');
      await FinanceGateRefs.refresh();
      if (!mounted) return;
      setState(() {
        _staff = [
          for (final s in (data['staff'] as List? ?? const []))
            if (s is Map) Map<String, dynamic>.from(s),
        ];
        _totalSalaries = _dbl(data['totalSalaries']) ?? 0;
        _withoutSalary = (data['withoutSalary'] as num?)?.toInt() ?? 0;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _serverMessage(error, 'تعذر تحميل المرتبات. اسحب للتحديث.');
      });
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _edit(Map<String, dynamic> s) async {
    final result = await _ask(s);
    if (result == null || !mounted) return;
    try {
      final r = await _api.put<Object>(
        ApiEndpoints.staffPayFor((s['id'] as num).toInt()),
        data: {'monthlySalary': result.salary, 'sharePercent': result.percent},
      );
      final body = r.data;
      _toast(body is Map ? '${body['message'] ?? 'اتحفظ'}' : 'اتحفظ');
      await _load();
    } on Object catch (error) {
      _toast(_serverMessage(error, 'تعذر الحفظ'));
    }
  }

  Future<({double? salary, double? percent})?> _ask(Map<String, dynamic> s) {
    final salary = TextEditingController(text: s['monthlySalary'] == null ? '' : '${_dbl(s['monthlySalary'])}'.replaceAll(RegExp(r'\.0$'), ''));
    final percent = TextEditingController(text: s['sharePercent'] == null ? '' : '${_dbl(s['sharePercent'])}'.replaceAll(RegExp(r'\.0$'), ''));
    final couriers = s['type'] == 'couriers';
    return showDialog<({double? salary, double? percent})>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setLocal) {
          final sv = salary.text.trim().isEmpty ? null : double.tryParse(salary.text.trim());
          final pv = percent.text.trim().isEmpty ? null : double.tryParse(percent.text.trim());
          final salaryOk = salary.text.trim().isEmpty || (sv != null && sv >= 0 && sv <= 1000000);
          final percentOk = percent.text.trim().isEmpty || (pv != null && pv >= 0 && pv <= 100);
          final valid = salaryOk && percentOk;
          InputDecoration deco(String label, String suffix, String helper, bool ok) => InputDecoration(
                isDense: true,
                labelText: label,
                suffixText: suffix,
                helperText: helper,
                errorText: ok ? null : helper,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              );
          return AlertDialog(
            title: Text('${s['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${s['typeLabel'] ?? ''} · هيتطبق بعد موافقة الأدمن العام.',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.5)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: salary,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    onChanged: (_) => setLocal(() {}),
                    decoration: deco('المرتب الشهري', 'ج.م', 'فاضي = مش متحدد', salaryOk),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: percent,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    onChanged: (_) => setLocal(() {}),
                    decoration: deco('النسبة من عمولة التطبيق', '%', 'من 0 لـ 100% · فاضي = مفيش نسبة', percentOk),
                  ),
                  if (pv != null && percentOk) ...[
                    const SizedBox(height: 8),
                    Text(
                      'مثال: منتج بـ 100 ج.م وعمولة التطبيق 2 ج.م ← نصيبه ${(2 * pv / 100).toStringAsFixed(2)} ج.م',
                      style: TextStyle(color: AppColors.successDark, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                  if (couriers) ...[
                    const SizedBox(height: 8),
                    Text('مشرف المناديب: النسبة من عمولة التطبيق على التوصيل بس.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialog).pop(), child: const Text('إلغاء')),
              FilledButton(
                onPressed: valid ? () => Navigator.of(dialog).pop((salary: sv, percent: pv)) : null,
                child: const Text('ابعت للموافقة'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: const Text('مرتبات ونسب الموظفين', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'النسب الموزّعة',
            icon: const Icon(Icons.pie_chart_outline_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StaffSharesScreen())),
          ),
        ],
      ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            ScrollFx(child: _summaryCard()),
            const SizedBox(height: 14),
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ابحث بالاسم أو الموبايل',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.cardBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.cardBorder)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final t in _types) ...[
                    ChoiceChip(
                      label: Text(t.$2, style: const TextStyle(fontSize: 11.5)),
                      selected: _type == t.$1,
                      onSelected: (_) {
                        setState(() => _type = t.$1);
                        _load();
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_loading && _staff.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _staff.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else if (_staff.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Text('مفيش موظفين هنا', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else
              for (final s in _staff) ...[
                ScrollFx(child: _tile(s)),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }

  Widget _summaryCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.successLight, borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.payments_outlined, color: AppColors.successDark, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('إجمالي المرتبات الشهرية', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text('${_num(_totalSalaries)} ج.م',
                      style: TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
                ]),
              ),
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SalaryRunScreen()));
                  if (mounted) _load();
                },
                icon: const Icon(Icons.send_outlined, size: 16),
                label: const Text('صرف المرتبات'),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryDark),
              ),
            ]),
            const SizedBox(height: 10),
            Text(
              'النسبة بتتحسب من عمولة التطبيق على البيعة، مش من سعر المنتج: المشرف المسئول عن المنتج ومدير الحركة بتاعه '
              'والمدير التنفيذي كل واحد ياخد نسبته، والباقي للتطبيق. بتنزل محافظهم أوتوماتيك، ولو البيعة اتلغت بتتسحب. '
              'مشرف المناديب نسبته من عمولة التوصيل بس.'
              '${_withoutSalary > 0 ? '\n$_withoutSalary موظف لسه ملوش مرتب متحدد.' : ''}',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5, height: 1.5),
            ),
          ],
        ),
      );

  Widget _tile(Map<String, dynamic> s) {
    final id = (s['id'] as num).toInt();
    final image = '${s['imageUrl'] ?? ''}'.trim();
    final salary = s['monthlySalary'];
    final percent = s['sharePercent'];
    final manager = '${s['managerName'] ?? ''}'.trim();
    final frozen = s['isFrozen'] == true;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _edit(s),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.surfaceHighlight,
                backgroundImage: image.startsWith('http') ? NetworkImage(image) : null,
                child: image.startsWith('http') ? null : Icon(Icons.badge_outlined, color: AppColors.textSecondary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${s['name'] ?? '—'}${frozen ? ' (موقوف)' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.ink, fontSize: 13.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(
                      '${s['typeLabel'] ?? ''}${manager.isEmpty ? '' : ' · مدير الحركة: $manager'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                    ),
                    const SizedBox(height: 4),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      _pill(salary == null ? 'مرتب: مش متحدد' : 'مرتب ${_num(salary)} ج.م', salary != null),
                      _pill(percent == null ? 'نسبة: مش متحددة' : 'نسبة ${_num(percent)}%', percent != null),
                    ]),
                    FinanceGateBadge(lookup: () => FinanceGateRefs.forEndpoint(ApiEndpoints.staffPayFor(id)), onChanged: _load),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, bool set) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: set ? AppColors.successLight : AppColors.surfaceHighlight,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(text,
            style: TextStyle(
              color: set ? AppColors.successDark : AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            )),
      );
}

/// صرف مرتبات الشهر (`api/StaffPay/salaries`): المشرف المالي بيبعت الطلب، والأدمن العام يوافق،
/// وبعد الموافقة المرتبات بتنزل محافظ الموظفين (مرة واحدة لكل موظف في الشهر).
class SalaryRunScreen extends StatefulWidget {
  const SalaryRunScreen({super.key});

  @override
  State<SalaryRunScreen> createState() => _SalaryRunScreenState();
}

class _SalaryRunScreenState extends State<SalaryRunScreen> {
  late String _month;
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  static String _fmt(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _month = _fmt(DateTime.now());
    _load();
  }

  List<String> get _months {
    final now = DateTime.now();
    return [for (var i = 0; i < 4; i++) _fmt(DateTime(now.year, now.month - i))];
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.get<Object>(ApiEndpoints.staffSalaries, queryParameters: {'month': _month});
      final body = r.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map) throw const FormatException('bad salaries');
      await FinanceGateRefs.refresh();
      if (!mounted) return;
      setState(() {
        _data = Map<String, dynamic>.from(data);
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _serverMessage(error, 'تعذر تحميل المرتبات. اسحب للتحديث.');
      });
    }
  }

  Future<void> _pay() async {
    final total = _dbl(_data?['unpaidTotal']) ?? 0;
    final count = (_data?['unpaidCount'] as num?)?.toInt() ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('صرف مرتبات $_month'),
        content: Text('$count موظف · ${_num(total)} ج.م\nهيتبعت للأدمن العام، وبعد موافقته المرتبات تنزل محافظهم.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(dialog).pop(true), child: const Text('ابعت للموافقة')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sending = true);
    try {
      final r = await _api.post<Object>(ApiEndpoints.staffSalariesPay, data: {'month': _month, 'amount': total});
      final body = r.data;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(body is Map ? '${body['message'] ?? 'اتبعت'}' : 'اتبعت'), behavior: SnackBarBehavior.floating));
      await _load();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_serverMessage(error, 'تعذر إرسال الطلب')), behavior: SnackBarBehavior.floating));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final staff = [
      for (final s in (d?['staff'] as List? ?? const []))
        if (s is Map) Map<String, dynamic>.from(s),
    ];
    final unpaid = (d?['unpaidCount'] as num?)?.toInt() ?? 0;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: const Text('صرف المرتبات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            SizedBox(
              height: 36,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final m in _months) ...[
                  ChoiceChip(
                    label: Text(m, style: const TextStyle(fontSize: 12)),
                    selected: _month == m,
                    onSelected: (_) {
                      setState(() => _month = m);
                      _load();
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ]),
            ),
            const SizedBox(height: 12),
            if (_loading && d == null)
              const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null && d == null)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('لسه متصرفتش', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  Text('${_num(d?['unpaidTotal'])} ج.م · $unpaid موظف',
                      style: TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('اتصرف: ${_num(d?['paidTotal'])} ج.م',
                      style: TextStyle(color: AppColors.successDark, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: unpaid == 0 || _sending ? null : _pay,
                    icon: const Icon(Icons.send_outlined, size: 16),
                    label: Text(unpaid == 0 ? 'كل المرتبات اتصرفت' : 'ابعت صرف المرتبات للأدمن'),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primaryDark),
                  ),
                  FinanceGateBadge(
                    lookup: () => FinanceGateRefs.forEndpoint(ApiEndpoints.staffSalariesPay, bodyKey: 'month', bodyValue: _month),
                    onChanged: _load,
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              if (staff.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: Text('مفيش موظفين ليهم مرتب متحدد', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                )
              else
                for (final s in staff)
                  Card(
                    elevation: 0,
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12), side: BorderSide(color: AppColors.cardBorder)),
                    child: ListTile(
                      dense: true,
                      title: Text('${s['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text('${s['typeLabel'] ?? ''}', style: const TextStyle(fontSize: 11.5)),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${_num(s['salary'])} ج.م', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text(s['paid'] == true ? 'اتصرف' : 'لسه',
                              style: TextStyle(
                                fontSize: 11,
                                color: s['paid'] == true ? AppColors.successDark : AppColors.textSecondary,
                                fontWeight: FontWeight.bold,
                              )),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

/// النسب اللي اتوزّعت على الموظفين من عمولات البيع (`api/StaffPay/shares`).
class StaffSharesScreen extends StatefulWidget {
  const StaffSharesScreen({super.key});

  @override
  State<StaffSharesScreen> createState() => _StaffSharesScreenState();
}

class _StaffSharesScreenState extends State<StaffSharesScreen> {
  int _days = 30;
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.get<Object>(ApiEndpoints.staffShares, queryParameters: {'days': _days});
      final body = r.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map) throw const FormatException('bad shares');
      if (!mounted) return;
      setState(() {
        _data = Map<String, dynamic>.from(data);
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = _serverMessage(error, 'تعذر التحميل. اسحب للتحديث.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final staff = [
      for (final s in (d?['staff'] as List? ?? const []))
        if (s is Map) Map<String, dynamic>.from(s),
    ];
    final commission = _dbl(d?['commission']) ?? 0;
    final distributed = _dbl(d?['distributed']) ?? 0;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: const Text('النسب الموزّعة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Wrap(spacing: 6, children: [
              for (final days in const [7, 30, 90])
                ChoiceChip(
                  label: Text('آخر $days يوم', style: const TextStyle(fontSize: 12)),
                  selected: _days == days,
                  onSelected: (_) {
                    setState(() => _days = days);
                    _load();
                  },
                ),
            ]),
            const SizedBox(height: 12),
            if (d == null && _error == null)
              const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('عمولة التطبيق على ${d['sales'] ?? 0} بيعة', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  Text('${_num(commission)} ج.م', style: TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('للموظفين ${_num(distributed)} ج.م · للتطبيق ${_num(commission - distributed)} ج.م',
                      style: TextStyle(color: AppColors.successDark, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(height: 12),
              if (staff.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: Text('مفيش نسب اتوزعت في الفترة دي', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                )
              else
                for (final s in staff)
                  Card(
                    elevation: 0,
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12), side: BorderSide(color: AppColors.cardBorder)),
                    child: ListTile(
                      dense: true,
                      title: Text('${s['name'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text('${s['sales'] ?? 0} بيعة', style: const TextStyle(fontSize: 11.5)),
                      trailing: Text('${_num(s['total'])} ج.م', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}
