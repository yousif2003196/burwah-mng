import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/products/data/datasources/product_promotion_api_data_source.dart';
import 'package:barwah_app/features/products/presentation/screens/vip_banners_screen.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';

/// إعلانات VIP في بنر الرئيسية. كل محافظة ليها بنر لوحدها: المدير التنفيذي بيحدد الحد الافتراضي،
/// ويقدر يدي أي محافظة حد خاص بيها. مشرفا المنتجات ووصلني بيشوفوا محافظات نطاقهم بس.
class HeadSupervisorVipScreen extends StatefulWidget {
  const HeadSupervisorVipScreen({super.key});

  @override
  State<HeadSupervisorVipScreen> createState() =>
      _HeadSupervisorVipScreenState();
}

class _HeadSupervisorVipScreenState extends State<HeadSupervisorVipScreen> {
  ProductPromotionApiDataSource get _api => sl<ProductPromotionApiDataSource>();

  final TextEditingController _search = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _error;
  int? _limit;
  int _draft = 0;
  int _running = 0;
  int _waiting = 0;
  int _pending = 0;
  List<VipGovernorateCount> _governorates = const [];
  bool _onlyBusy = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _t(String arabic, String english) =>
      headSupervisorText(context, arabic: arabic, english: english);

  Future<void> _load() async {
    try {
      final settings = await _api.loadVipSettings();
      if (!mounted) return;
      setState(() {
        _limit = settings.limit;
        if (!_saving) _draft = settings.limit;
        _running = settings.running;
        _waiting = settings.waiting;
        _pending = settings.pendingRequests;
        _governorates = settings.governorates;
        _error = null;
        _loading = false;
      });
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor vip settings',
      ));
      if (!mounted) return;
      setState(() {
        _error = _t('تعذر تحميل إعدادات VIP من السيرفر.',
            'Could not load the VIP settings.');
        _loading = false;
      });
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveDefault() async {
    setState(() => _saving = true);
    try {
      await _api.saveVipLimit(_draft);
      await _load();
      if (!mounted) return;
      _toast(
          _t('تم حفظ الحد الافتراضي: $_draft', 'Default limit saved: $_draft'));
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor vip limit',
      ));
      if (!mounted) return;
      _toast(_t('تعذر حفظ الحد. حاول مرة أخرى.',
          'Could not save the limit. Try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openGovernorate(VipGovernorateCount g) async {
    final changed = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _GovernorateLimitSheet(
        governorate: g,
        defaultLimit: _limit ?? 0,
        api: _api,
      ),
    );
    if (changed == null || !mounted) return;
    _toast(changed);
    await _load();
  }

  List<VipGovernorateCount> get _visible {
    final query = _search.text.trim();
    return _governorates.where((g) {
      if (_onlyBusy && !g.needsAttention) return false;
      return query.isEmpty || g.name.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
        title: Text(
          _t('إعلانات VIP والبنرات', 'VIP ads & banners'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _Panel(
                child: Column(children: [
                  Text(_error!, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () {
                      setState(() => _loading = true);
                      _load();
                    },
                    child: Text(_t('إعادة المحاولة', 'Retry')),
                  ),
                ]),
              )
            else ...[
              _buildDefaultCard(),
              const SizedBox(height: 12),
              _buildTotals(),
              const SizedBox(height: 16),
              _buildListHeader(),
              const SizedBox(height: 8),
              _buildSearch(),
              for (final g in _visible) ...[
                const SizedBox(height: 8),
                _GovernorateCard(
                  governorate: g,
                  t: _t,
                  onTap: () => _openGovernorate(g),
                ),
              ],
              if (_visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _t('مفيش محافظات بالشكل ده.', 'No governorates match.'),
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            _buildBannersEntry(),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultCard() {
    final limit = _limit ?? 0;
    return _Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          _t('الحد الافتراضي لكل محافظة', 'Default limit per governorate'),
          style: TextStyle(
              color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          _t('بيتطبق على أي محافظة ملهاش حد خاص. كل محافظة ليها بنر لوحدها، والإعلان المنتظر مدته بتبدأ لما يدخل البنر.',
              'Applies to every governorate without its own limit. Each governorate has its own banner; a waiting ad\'s days start when it enters.'),
          style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
        const SizedBox(height: 12),
        Row(children: [
          IconButton.outlined(
            tooltip: _t('تقليل', 'Decrease'),
            onPressed:
                _saving || _draft <= 0 ? null : () => setState(() => _draft--),
            icon: const Icon(Icons.remove),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              '$_draft',
              style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.bold),
            ),
          ),
          IconButton.outlined(
            tooltip: _t('زيادة', 'Increase'),
            onPressed: _saving || _draft >= 100
                ? null
                : () => setState(() => _draft++),
            icon: const Icon(Icons.add),
          ),
          const Spacer(),
          FilledButton(
            onPressed: _saving || _draft == limit ? null : _saveDefault,
            style:
                FilledButton.styleFrom(backgroundColor: AppColors.primaryDark),
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Text(_t('حفظ', 'Save')),
          ),
        ]),
      ]),
    );
  }

  Widget _buildTotals() {
    Widget tile(String value, String label, Color color) => Expanded(
          child: _Panel(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Column(children: [
              Text(value,
                  style: TextStyle(
                      color: color, fontSize: 20, fontWeight: FontWeight.w800)),
              Text(label,
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: AppColors.textSecondary, fontSize: 11)),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text(
            _t('كل المحافظات مع بعض', 'All governorates together'),
            style: TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.bold),
          ),
        ),
        TextButton.icon(
          onPressed: _showHelp,
          icon: const Icon(Icons.help_outline, size: 18),
          label: Text(_t('معنى الأرقام', 'What these mean'),
              style: const TextStyle(fontSize: 12)),
        ),
      ]),
      Row(children: [
        tile('$_running', _t('منشور في البنرات', 'In the banners'),
            AppColors.primaryDark),
        const SizedBox(width: 8),
        tile('$_waiting', _t('في الطابور (مدفوع)', 'Queued (paid)'),
            AppColors.warningDark),
        const SizedBox(width: 8),
        tile('$_pending', _t('طلبات لسه متراجعتش', 'Not reviewed yet'),
            AppColors.infoDark),
      ]),
    ]);
  }

  void _showHelp() {
    Widget item(Color color, String title, String body) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Icon(Icons.circle, size: 10, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(body,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                  ]),
            ),
          ]),
        );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              _t('إزاي تقرا الصفحة دي', 'How to read this page'),
              style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _t('كل محافظة ليها بنر VIP لوحدها في الرئيسية، وعدد أماكنه محدود.',
                  'Each governorate has its own VIP banner on the home page, with a limited number of places.'),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            item(
                AppColors.primaryDark,
                _t('منشور في البنرات («3 من 5 أماكن»)',
                    'In the banners ("3 of 5 places")'),
                _t('إعلانات ظاهرة في البنر دلوقتي ومدتها شغالة، من عدد الأماكن المسموح بيها في المحافظة.',
                    'Ads shown in the banner now with their days running, out of the places the governorate allows.')),
            item(
                AppColors.warningDark,
                _t('في الطابور (مدفوع)', 'Queued (paid)'),
                _t('إعلانات اتوافق عليها واتدفع تمنها بس البنر مليان. مدتها مبتبدأش غير لما مكان يفضى، والأقدم بيدخل الأول. لو الرقم ده كبير زوّد أماكن المحافظة.',
                    'Approved, paid ads waiting because the banner is full. Their days start only when a place frees up, oldest first. If this is high, add places.')),
            item(
                AppColors.infoDark,
                _t('طلبات لسه متراجعتش', 'Not reviewed yet'),
                _t('طلبات ترقية لـ VIP محدش وافق عليها أو رفضها لسه. لو الرقم ده كبير يبقى المسئول عن المحافظة متأخر.',
                    'VIP requests nobody has approved or rejected yet. If this is high, whoever handles the governorate is behind.')),
            item(
                AppColors.dangerDark,
                _t('المسئول', 'Who handles it'),
                _t('مين بيستلم طلبات المحافظة فعلًا حسب نطاق المشرفين: مشرف المنطقة، ولو مفيش فالمشرف العام، ولو مفيش فمدير الحركة العام وبعده انت. البرتقالي والأحمر معناهم إن المحافظة محتاجة مشرف.',
                    'Who really receives the governorate\'s requests by the supervisors\' areas: the area supervisor, else the general supervisor, else the general traffic manager and then you. Orange and red mean the governorate needs a supervisor.')),
          ]),
        ),
      ),
    );
  }

  Widget _buildListHeader() {
    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsetsDirectional.only(start: 6),
          child: ChoiceChip(
            label: Text(label, style: const TextStyle(fontSize: 12)),
            selected: selected,
            onSelected: (_) => onTap(),
          ),
        );
    return Row(children: [
      Expanded(
        child: Text(
          _t('المحافظات', 'Governorates'),
          style: TextStyle(
              color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
      chip(_t('الكل', 'All'), !_onlyBusy,
          () => setState(() => _onlyBusy = false)),
      chip(_t('محتاجة تدخل', 'Needs action'), _onlyBusy,
          () => setState(() => _onlyBusy = true)),
    ]);
  }

  Widget _buildSearch() {
    return TextField(
      controller: _search,
      decoration: InputDecoration(
        hintText: _t('دوّر على محافظة', 'Search a governorate'),
        prefixIcon: const Icon(Icons.search, size: 20),
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
      ),
    );
  }

  Widget _buildBannersEntry() {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const VipBannersScreen()),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(children: [
            MotionIcon(Icons.view_carousel_outlined, color: AppColors.infoDark),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t('بنرات قسم VIP', 'VIP section banners'),
                      style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                    Text(
                      _t('إضافة البنرات وتعديلها وإيقافها وحذفها',
                          'Add, edit, pause and delete banners'),
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ]),
            ),
            MotionIcon(Icons.chevron_left, color: AppColors.textSecondary),
          ]),
        ),
      ),
    );
  }
}

String _kindLabel(VipSupervisorKind kind, String Function(String, String) t) =>
    switch (kind) {
      VipSupervisorKind.both => t('منتجات', 'Products'),
      VipSupervisorKind.used => t('مستعمل', 'Used'),
      VipSupervisorKind.newGoods => t('جديد', 'New'),
    };

String _names(List<VipSupervisor> list) {
  final names = list.map((s) => s.name).where((n) => n.isNotEmpty).toList();
  if (names.isEmpty) return '';
  return names.length <= 2
      ? names.join('، ')
      : '${names.take(2).join('، ')} +${names.length - 2}';
}

/// سطر «المسئول» في كارت المحافظة: النص ولونه وأيقونته.
({String text, Color color, IconData icon}) _responsibleLine(
    VipResponsibility r, String Function(String, String) t) {
  final area = _names(r.supervisors);
  final general = _names(r.fallback);
  switch (r.coverage) {
    case VipCoverage.full:
      return (
        text: t('المسئول: $area', 'Handled by: $area'),
        color: AppColors.textSecondary,
        icon: Icons.verified_user_outlined,
      );
    case VipCoverage.partial:
      return (
        text: general.isEmpty
            ? t('$area بيغطي بعض المدن بس، والباقي مالوش حد',
                '$area covers some cities only; the rest has nobody')
            : t('$area بيغطي بعض المدن بس، والباقي للمشرف العام $general',
                '$area covers some cities; the rest goes to $general'),
        color: AppColors.warningDark,
        icon: Icons.warning_amber_rounded,
      );
    case VipCoverage.general:
      return (
        text: t('مفيش مشرف للمحافظة: الطلبات بتروح للمشرف العام $general',
            'No area supervisor: requests go to the general supervisor $general'),
        color: AppColors.warningDark,
        icon: Icons.warning_amber_rounded,
      );
    case VipCoverage.none:
      return (
        text: t('مفيش أي مشرف: الطلبات بتروح لمدير الحركة العام وبعده ليك',
            'No supervisor at all: requests go to the general traffic manager, then you'),
        color: AppColors.dangerDark,
        icon: Icons.error_outline,
      );
    case VipCoverage.owner:
      return (
        text: t('كل إعلان بيروح لمشرف مكان صاحبه',
            'Each ad goes to the supervisor of its owner\'s place'),
        color: AppColors.textSecondary,
        icon: Icons.person_pin_circle_outlined,
      );
    case VipCoverage.unknown:
      return (
        text: t('المسئول غير معروف', 'Unknown'),
        color: AppColors.textSecondary,
        icon: Icons.help_outline,
      );
  }
}

class _GovernorateCard extends StatelessWidget {
  const _GovernorateCard({
    required this.governorate,
    required this.t,
    required this.onTap,
  });

  final VipGovernorateCount governorate;
  final String Function(String, String) t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = governorate;
    final progress =
        g.limit <= 0 ? 0.0 : (g.running / g.limit).clamp(0.0, 1.0).toDouble();
    final who = _responsibleLine(g.responsibility, t);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Flexible(
                  child: Text(
                    g.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                _Tag(
                  label: g.isCustom
                      ? t('حد خاص', 'Own limit')
                      : t('افتراضي', 'Default'),
                  highlighted: g.isCustom,
                ),
                const Spacer(),
                Icon(Icons.chevron_left,
                    size: 18, color: AppColors.textSecondary),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Text(
                  t('${g.running} من ${g.limit} أماكن مليانة',
                      '${g.running} of ${g.limit} places taken'),
                  style: TextStyle(
                      color: g.isFull ? AppColors.warningDark : AppColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
                if (g.isFull) ...[
                  const SizedBox(width: 6),
                  _Tag(label: t('البنر مليان', 'Full'), highlighted: false),
                ],
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppColors.cardBorder,
                  color:
                      g.isFull ? AppColors.warningDark : AppColors.primaryDark,
                ),
              ),
              if (g.waiting > 0 || g.pendingRequests > 0) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (g.waiting > 0)
                    _CountChip(
                      icon: Icons.hourglass_bottom,
                      text: t('في الطابور: ${g.waiting} (مدفوع)',
                          'Queued: ${g.waiting} (paid)'),
                      color: AppColors.warningDark,
                    ),
                  if (g.pendingRequests > 0)
                    _CountChip(
                      icon: Icons.pending_actions_outlined,
                      text: t('لسه متراجعتش: ${g.pendingRequests}',
                          'Not reviewed: ${g.pendingRequests}'),
                      color: AppColors.infoDark,
                    ),
                ]),
              ],
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(who.icon, size: 15, color: who.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    who.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: who.color, fontSize: 11.5),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip(
      {required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(
                  color: color, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// تعديل حد محافظة واحدة. بيرجّع رسالة النجاح لو اتحفظ.
class _GovernorateLimitSheet extends StatefulWidget {
  const _GovernorateLimitSheet({
    required this.governorate,
    required this.defaultLimit,
    required this.api,
  });

  final VipGovernorateCount governorate;
  final int defaultLimit;
  final ProductPromotionApiDataSource api;

  @override
  State<_GovernorateLimitSheet> createState() => _GovernorateLimitSheetState();
}

class _GovernorateLimitSheetState extends State<_GovernorateLimitSheet> {
  late int _draft = widget.governorate.limit;
  bool _saving = false;
  String? _error;
  VipGovernorateDetails? _details;
  String? _detailsError;

  String _t(String arabic, String english) =>
      headSupervisorText(context, arabic: arabic, english: english);

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    try {
      final details = await widget.api
          .loadVipGovernorateDetails(widget.governorate.governorateId);
      if (!mounted) return;
      setState(() {
        _details = details;
        _detailsError = null;
      });
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'head supervisor vip governorate details',
      ));
      if (!mounted) return;
      setState(() => _detailsError = error is StateError
          ? error.message
          : _t('تعذر تحميل تفاصيل البنر.',
              'Could not load the banner details.'));
    }
  }

  /// «من 3 أيام» / «فاضل يومين».
  String _ago(DateTime? at) {
    if (at == null) return '';
    final d = DateTime.now().difference(at);
    if (d.inDays >= 1) return _t('من ${d.inDays} يوم', '${d.inDays}d ago');
    if (d.inHours >= 1) return _t('من ${d.inHours} ساعة', '${d.inHours}h ago');
    return _t('من ${d.inMinutes.clamp(1, 59)} دقيقة',
        '${d.inMinutes.clamp(1, 59)}m ago');
  }

  String _left(DateTime? at) {
    if (at == null) return '';
    final d = at.difference(DateTime.now());
    if (d.inDays >= 1) return _t('فاضل ${d.inDays} يوم', '${d.inDays}d left');
    if (d.inHours >= 1) {
      return _t('فاضل ${d.inHours} ساعة', '${d.inHours}h left');
    }
    return _t('بيخلص خلال ساعة', 'Ends within the hour');
  }

  Widget _section(
      String title, String hint, Color color, List<Widget> rows, String empty) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title,
            style: TextStyle(
                color: color, fontSize: 13, fontWeight: FontWeight.bold)),
        Text(hint,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
        const SizedBox(height: 6),
        if (rows.isEmpty)
          Text(empty,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5))
        else
          ...rows,
      ]),
    );
  }

  Widget _row(String leading, String title, String subtitle, String trailing) =>
      Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.scaffold,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(children: [
          if (leading.isNotEmpty) ...[
            Text(leading,
                style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
              if (subtitle.isNotEmpty)
                Text(subtitle,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 11)),
            ]),
          ),
          Text(trailing,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
        ]),
      );

  List<Widget> _buildDetails() {
    final d = _details;
    if (d == null) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _detailsError != null
              ? Text(_detailsError!,
                  style: TextStyle(color: AppColors.dangerDark, fontSize: 12))
              : const Center(
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))),
        ),
      ];
    }
    return [
      _section(
        _t('في الطابور (${d.waiting.length})', 'Queue (${d.waiting.length})'),
        _t('مدفوعين ومستنيين مكان، بالترتيب اللي هيدخلوا بيه.',
            'Paid and waiting for a place, in the order they enter.'),
        AppColors.warningDark,
        [
          for (var i = 0; i < d.waiting.length; i++)
            _row('${i + 1}', d.waiting[i].title, d.waiting[i].owner,
                _ago(d.waiting[i].since)),
        ],
        _t('مفيش حد مستني.', 'Nobody is waiting.'),
      ),
      _section(
        _t('طلبات لسه متراجعتش (${d.pending.length})',
            'Not reviewed yet (${d.pending.length})'),
        _t('محدش وافق عليها أو رفضها لسه، الأقدم الأول.',
            'Nobody approved or rejected them yet, oldest first.'),
        AppColors.infoDark,
        [
          for (final r in d.pending)
            _row('', r.title, r.owner, _ago(r.createdAt)),
        ],
        _t('مفيش طلبات متأخرة.', 'No requests waiting.'),
      ),
      _section(
        _t('منشور في البنر (${d.running.length})',
            'In the banner (${d.running.length})'),
        _t('الأقرب يخلص الأول، ومكانه بيروح لأول واحد في الطابور.',
            'Soonest to end first; its place goes to the first in the queue.'),
        AppColors.primaryDark,
        [
          for (final a in d.running)
            _row('', a.title, a.owner, _left(a.endsAt)),
        ],
        _t('البنر فاضي.', 'The banner is empty.'),
      ),
    ];
  }

  Widget _buildResponsibility(VipGovernorateCount g) {
    final r = g.responsibility;
    final who = _responsibleLine(r, _t);
    Widget tag(VipSupervisor s) => _Tag(
          label: [
            s.name,
            _kindLabel(s.kind, _t),
            if (s.cities > 0) _t('${s.cities} مدن', '${s.cities} cities'),
          ].join(' · '),
          highlighted: false,
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          _t('مين بيستلم طلبات المحافظة', 'Who handles this governorate'),
          style: TextStyle(
              color: AppColors.ink, fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        _Note(text: who.text, warning: r.needsAttention),
        if (r.supervisors.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_t('مشرفين المنطقة', 'Area supervisors'),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in r.supervisors) tag(s),
          ]),
        ],
        if (r.fallback.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
              _t('المشرفين العامين (لأي مكان مالوش مشرف)',
                  'General supervisors (for places with none)'),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in r.fallback) tag(s),
          ]),
        ],
      ]),
    );
  }

  Future<void> _save(int? limit) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final started = await widget.api
          .saveGovernorateVipLimit(widget.governorate.governorateId, limit);
      if (!mounted) return;
      final name = widget.governorate.name;
      final value = limit ?? widget.defaultLimit;
      final extra = started > 0
          ? _t(' ودخل البنر $started إعلان من المنتظرين.',
              ' and $started waiting ads entered the banner.')
          : '';
      Navigator.of(context).pop(limit == null
          ? _t('$name رجعت للحد الافتراضي ($value)$extra',
              '$name is back to the default ($value)$extra')
          : _t('حد $name بقى $value$extra', '$name limit is now $value$extra'));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is StateError
            ? error.message
            : _t('تعذر الحفظ. حاول تاني.', 'Could not save. Try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.governorate;
    final freed = _draft - g.running;
    final entering = freed > 0 ? (freed < g.waiting ? freed : g.waiting) : 0;
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            16, 10, 16, 24 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Flexible(
                child: Text(
                  g.name,
                  style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              _Tag(
                label: g.isCustom
                    ? _t('حد خاص', 'Own limit')
                    : _t('افتراضي', 'Default'),
                highlighted: g.isCustom,
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              _MiniStat(
                  value: '${g.running} / ${g.limit}',
                  label: _t('أماكن مليانة', 'Places taken'),
                  color: AppColors.primaryDark),
              const SizedBox(width: 8),
              _MiniStat(
                  value: '${g.waiting}',
                  label: _t('في الطابور', 'Queued'),
                  color: AppColors.warningDark),
              const SizedBox(width: 8),
              _MiniStat(
                  value: '${g.pendingRequests}',
                  label: _t('لسه متراجعتش', 'Not reviewed'),
                  color: AppColors.infoDark),
            ]),
            _buildResponsibility(g),
            const SizedBox(height: 16),
            Text(
              _t('عدد أماكن بنر VIP في ${g.name}',
                  'VIP banner places in ${g.name}'),
              style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(children: [
              IconButton.outlined(
                tooltip: _t('تقليل', 'Decrease'),
                onPressed: _saving || _draft <= 0
                    ? null
                    : () => setState(() => _draft--),
                icon: const Icon(Icons.remove),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  '$_draft',
                  style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 24,
                      fontWeight: FontWeight.w800),
                ),
              ),
              IconButton.outlined(
                tooltip: _t('زيادة', 'Increase'),
                onPressed: _saving || _draft >= 100
                    ? null
                    : () => setState(() => _draft++),
                icon: const Icon(Icons.add),
              ),
            ]),
            if (entering > 0) ...[
              const SizedBox(height: 8),
              _Note(
                text: _t(
                    'لما تحفظ، أقدم $entering من الإعلانات المنتظرة هتدخل البنر على طول وتبدأ مدتها.',
                    'On save, the $entering oldest waiting ads enter the banner at once.'),
                warning: false,
              ),
            ] else if (_draft < g.running) ...[
              const SizedBox(height: 8),
              _Note(
                text: _t(
                    'الحد أقل من المنشور دلوقتي (${g.running}): الإعلانات الجارية تكمل مدتها، ومفيش إعلان جديد هيدخل لحد ما العدد يقل.',
                    'Below the ads shown now (${g.running}): they finish their days and no new ad enters until the count drops.'),
                warning: true,
              ),
            ],
            ..._buildDetails(),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: TextStyle(color: AppColors.dangerDark, fontSize: 12)),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: FilledButton(
                  onPressed: _saving || (g.isCustom && _draft == g.limit)
                      ? null
                      : () => _save(_draft),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(_t('حفظ الحد', 'Save limit')),
                ),
              ),
              if (g.isCustom) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _saving ? null : () => _save(null),
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  child: Text(_t('رجّعها للافتراضي (${widget.defaultLimit})',
                      'Back to default (${widget.defaultLimit})')),
                ),
              ],
            ]),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(
      {required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.scaffold,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(children: [
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
          ]),
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.warning});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: (warning ? AppColors.warningDark : AppColors.primaryDark)
              .withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: warning ? AppColors.warningDark : AppColors.primaryDark,
            fontSize: 11,
          ),
        ),
      );
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.highlighted});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: highlighted
              ? AppColors.primaryDark.withValues(alpha: 0.1)
              : AppColors.scaffold,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color:
                highlighted ? AppColors.primaryDark : AppColors.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding ?? const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: child,
      );
}
