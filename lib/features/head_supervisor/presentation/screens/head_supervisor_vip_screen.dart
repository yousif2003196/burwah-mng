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
      _toast(_t('تم حفظ الحد الافتراضي: $_draft',
          'Default limit saved: $_draft'));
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
      if (_onlyBusy && g.waiting + g.pendingRequests == 0) return false;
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
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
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
          _t(
              'بيتطبق على أي محافظة ملهاش حد خاص. كل محافظة ليها بنر لوحدها، والإعلان المنتظر مدته بتبدأ لما يدخل البنر.',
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
    return Row(children: [
      tile('$_running', _t('منشور الآن', 'Shown now'), AppColors.primaryDark),
      const SizedBox(width: 8),
      tile('$_waiting', _t('مستني مكان', 'Waiting'), AppColors.warningDark),
      const SizedBox(width: 8),
      tile('$_pending', _t('طلبات بدون قرار', 'Awaiting decision'),
          AppColors.infoDark),
    ]);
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
      chip(_t('فيها انتظار', 'With waiting'), _onlyBusy,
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

String _supervisorsLabel(
    VipGovernorateCount g, String Function(String, String) t) {
  if (g.supervisors.isEmpty) {
    return g.governorateId == 0
        ? t('كل المشرفين', 'All supervisors')
        : t('بدون مشرف', 'No supervisor');
  }
  final names = g.supervisors.map((s) => s.name).toList();
  return names.length <= 2
      ? names.join('، ')
      : '${names.take(2).join('، ')} +${names.length - 2}';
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
                  label: g.isCustom ? t('حد خاص', 'Own limit') : t('افتراضي', 'Default'),
                  highlighted: g.isCustom,
                ),
                const Spacer(),
                Text(
                  '${g.running} / ${g.limit}',
                  style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_left,
                    size: 18, color: AppColors.textSecondary),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppColors.cardBorder,
                  color: g.isFull ? AppColors.warningDark : AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Text(
                  t('مستني: ${g.waiting}', 'Waiting: ${g.waiting}'),
                  style: TextStyle(color: AppColors.warningDark, fontSize: 11),
                ),
                const SizedBox(width: 12),
                Text(
                  t('بدون قرار: ${g.pendingRequests}',
                      'Awaiting: ${g.pendingRequests}'),
                  style: TextStyle(color: AppColors.infoDark, fontSize: 11),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    _supervisorsLabel(g, t),
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: AppColors.textSecondary, fontSize: 11),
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

  String _t(String arabic, String english) =>
      headSupervisorText(context, arabic: arabic, english: english);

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
    return Padding(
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
              label: g.isCustom ? _t('حد خاص', 'Own limit') : _t('افتراضي', 'Default'),
              highlighted: g.isCustom,
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            _MiniStat(value: '${g.running}', label: _t('منشور', 'Shown'), color: AppColors.primaryDark),
            const SizedBox(width: 8),
            _MiniStat(value: '${g.waiting}', label: _t('مستني مكان', 'Waiting'), color: AppColors.warningDark),
            const SizedBox(width: 8),
            _MiniStat(value: '${g.pendingRequests}', label: _t('بدون قرار', 'Awaiting'), color: AppColors.infoDark),
          ]),
          const SizedBox(height: 16),
          Text(
            _t('عدد أماكن بنر VIP في ${g.name}', 'VIP banner places in ${g.name}'),
            style: TextStyle(
                color: AppColors.ink, fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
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
          const SizedBox(height: 14),
          Text(
            _t('المشرفين المسئولين عن المحافظة', 'Supervisors of this governorate'),
            style: TextStyle(
                color: AppColors.ink, fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          if (g.supervisors.isEmpty)
            Text(
              g.governorateId == 0
                  ? _t('كل المشرفين بيشوفوا الإعلانات اللي ملهاش محافظة.',
                      'Every supervisor sees ads with no governorate.')
                  : _t('مفيش مشرف نطاقه المحافظة دي. طلباتها بتظهر للمشرفين اللي ملهمش نطاق.',
                      'No supervisor has this area; its requests show to supervisors with no area.'),
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            )
          else
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in g.supervisors)
                _Tag(
                  label:
                      '${s.name} · ${s.used ? _t('وصلني', 'Wasalny') : _t('منتجات', 'Products')}',
                  highlighted: false,
                ),
            ]),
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
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48)),
                child: Text(_t('رجّعها للافتراضي (${widget.defaultLimit})',
                    'Back to default (${widget.defaultLimit})')),
              ),
            ],
          ]),
        ],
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
            color: highlighted ? AppColors.primaryDark : AppColors.textSecondary,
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
