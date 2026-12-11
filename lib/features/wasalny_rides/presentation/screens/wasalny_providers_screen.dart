import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_application_details_screen.dart';
import 'package:barwah_app/features/wasalny_rides/data/wasalny_rides_api.dart';

/// طلبات الانضمام كمقدم خدمة وصلني: بتوصل لمشرف وصلني بس. قبول / تعليق / رفض /
/// إعادة مراجعة / محادثة.
class WasalnyProvidersScreen extends StatefulWidget {
  const WasalnyProvidersScreen({super.key});

  @override
  State<WasalnyProvidersScreen> createState() => _WasalnyProvidersScreenState();
}

class _WasalnyProvidersScreenState extends State<WasalnyProvidersScreen> {
  static const _pageSize = 30;

  bool _archive = false;
  final _search = TextEditingController();
  Timer? _debounce;
  List<WasalnyProviderApplication> _items = const [];
  int _total = 0;
  int _page = 1;
  int _pending = 0;
  int _archived = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await WasalnyRidesApi.applications(archive: _archive, q: _search.text, pageSize: _pageSize);
      if (!mounted) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        _page = 1;
        _pending = r.pending;
        _archived = r.archive;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = providerApplicationsServerMessage(error, 'تعذر تحميل الطلبات. اسحب للتحديث.');
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _items.length >= _total) return;
    setState(() => _loadingMore = true);
    try {
      final r = await WasalnyRidesApi.applications(archive: _archive, q: _search.text, page: _page + 1, pageSize: _pageSize);
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...r.items];
        _page++;
        _loadingMore = false;
      });
    } on Object {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _decide(WasalnyProviderApplication app, String decision) async {
    final reason = await askProviderDecision(context, app.toItem(), decision);
    if (reason == null || !mounted) return;
    setState(() => _busy.add(app.id));
    try {
      final message = await WasalnyRidesApi.decide(app.id, decision, reason.isEmpty ? null : reason);
      if (!mounted) return;
      _toast(message.isEmpty ? 'تم تسجيل القرار' : message);
      await _reload();
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, 'تعذر تسجيل القرار'));
    }
    if (mounted) setState(() => _busy.remove(app.id));
  }

  Future<void> _reopen(WasalnyProviderApplication app) async {
    final ok = await confirmProviderReopen(context, app.toItem());
    if (ok != true || !mounted) return;
    setState(() => _busy.add(app.id));
    try {
      final message = await WasalnyRidesApi.reopen(app.id);
      if (!mounted) return;
      _toast(message.isEmpty ? 'الطلب رجع لقيد المراجعة' : message);
      await _reload();
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, 'تعذر إعادة الطلب للمراجعة'));
    }
    if (mounted) setState(() => _busy.remove(app.id));
  }

  Future<void> _open(WasalnyProviderApplication app) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => WasalnyProviderDetailsScreen(applicationId: app.id, initial: app)),
    );
    if (changed == true && mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return BrandRefreshIndicator(
      onRefresh: _reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _loadMore();
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 120),
          children: [
            _segments(),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 450), _reload);
              },
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ابحث بالاسم أو الموبايل أو رقم العربية',
                prefixIcon: const Icon(Icons.search, size: 20),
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
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null || _items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 50),
                child: Column(children: [
                  Icon(_error != null ? Icons.cloud_off_outlined : Icons.directions_car_outlined,
                      size: 44, color: AppColors.textMuted),
                  const SizedBox(height: 10),
                  Text(
                    _error ?? (_archive ? 'مفيش قرارات سابقة' : 'مفيش طلبات انضمام لوصلني مستنية'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ]),
              )
            else ...[
              for (final app in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ApplicationCard(
                    app: app,
                    busy: _busy.contains(app.id),
                    onTap: () => _open(app),
                    onDecide: (d) => _decide(app, d),
                    onReopen: () => _reopen(app),
                  ),
                ),
              if (_loadingMore)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _segments() {
    Widget seg(String label, int count, bool archive) {
      final selected = _archive == archive;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            if (selected) return;
            setState(() => _archive = archive);
            _reload();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text('$label ($count)',
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textSecondary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                )),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(children: [seg('قيد المراجعة', _pending, false), seg('القرارات', _archived, true)]),
    );
  }
}

String _vehicleLine(WasalnyProviderApplication a) =>
    [a.vehicleType, a.vehicleModel, a.vehiclePlate].whereType<String>().join(' • ');

String _expiry(DateTime? d) {
  if (d == null) return '—';
  final s = '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  final days = d.difference(DateTime.now()).inDays;
  if (days < 0) return '$s (منتهية)';
  if (days <= 30) return '$s (فاضل $days يوم)';
  return s;
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({
    required this.app,
    required this.busy,
    required this.onTap,
    required this.onDecide,
    required this.onReopen,
  });

  final WasalnyProviderApplication app;
  final bool busy;
  final VoidCallback onTap;
  final ValueChanged<String> onDecide;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ProviderApplicationsAvatar(url: app.selfieUrl ?? app.profileImageUrl, name: app.name),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(app.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        Text(
                          [app.phone, app.place.isEmpty ? null : app.place].whereType<String>().join(' • '),
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  ProviderApplicationsStatusPill(app.status),
                ],
              ),
              const SizedBox(height: 8),
              if (_vehicleLine(app).isNotEmpty)
                Row(children: [
                  Icon(Icons.directions_car_outlined, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_vehicleLine(app), style: const TextStyle(fontSize: 12.5))),
                ]),
              const SizedBox(height: 4),
              Text(
                'رخصة القيادة: ${_expiry(app.drivingLicenseExpiry)} • رخصة العربية: ${_expiry(app.vehicleLicenseExpiry)}',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                app.isPending
                    ? 'اتقدم ${providerApplicationsAgo(app.submittedAt)}${app.attempts > 1 ? ' • محاولة ${app.attempts}' : ''}'
                    : 'القرار ${providerApplicationsStamp(app.decidedAt)}${app.decidedBy != null ? ' • ${app.decidedBy}' : ''}',
                style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
              ),
              if (!app.isPending && app.reason != null) ...[
                const SizedBox(height: 4),
                Text('السبب: ${app.reason}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
              const SizedBox(height: 10),
              if (app.isPending)
                ProviderApplicationsDecisionButtons(busy: busy, onDecide: onDecide)
              else
                ProviderApplicationsReopenButton(busy: busy, onTap: onReopen),
            ],
          ),
        ),
      ),
    );
  }
}

/// تفاصيل الطلب: البيانات الشخصية، البطاقة والسيلفي، بيانات العربية وصورتها،
/// ورخصة القيادة ورخصة العربية بتواريخ انتهائها.
class WasalnyProviderDetailsScreen extends StatefulWidget {
  const WasalnyProviderDetailsScreen({super.key, required this.applicationId, this.initial});

  final int applicationId;
  final WasalnyProviderApplication? initial;

  @override
  State<WasalnyProviderDetailsScreen> createState() => _WasalnyProviderDetailsScreenState();
}

class _WasalnyProviderDetailsScreenState extends State<WasalnyProviderDetailsScreen> {
  WasalnyProviderApplication? _app;
  String? _error;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _app = widget.initial;
    _load();
  }

  Future<void> _load() async {
    try {
      final app = await WasalnyRidesApi.application(widget.applicationId);
      if (mounted) {
        setState(() {
          _app = app;
          _error = null;
        });
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = providerApplicationsServerMessage(error, 'تعذر تحميل الطلب'));
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _run(Future<String> Function() action, String done, String failed) async {
    setState(() => _busy = true);
    try {
      final message = await action();
      if (!mounted) return;
      _changed = true;
      _toast(message.isEmpty ? done : message);
      await _load();
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, failed));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _decide(WasalnyProviderApplication app, String decision) async {
    final reason = await askProviderDecision(context, app.toItem(), decision);
    if (reason == null || !mounted) return;
    await _run(() => WasalnyRidesApi.decide(app.id, decision, reason.isEmpty ? null : reason), 'تم تسجيل القرار',
        'تعذر تسجيل القرار');
  }

  Future<void> _reopen(WasalnyProviderApplication app) async {
    final ok = await confirmProviderReopen(context, app.toItem());
    if (ok != true || !mounted) return;
    await _run(() => WasalnyRidesApi.reopen(app.id), 'الطلب رجع لقيد المراجعة', 'تعذر إعادة الطلب للمراجعة');
  }

  @override
  Widget build(BuildContext context) {
    final app = _app;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          title: Text(app?.name ?? 'طلب انضمام وصلني'),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
        ),
        body: app == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Text(_error!, style: TextStyle(color: AppColors.textSecondary)),
              )
            : BrandRefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
                  children: [
                    _box(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            ProviderApplicationsAvatar(url: app.selfieUrl ?? app.profileImageUrl, name: app.name, size: 58),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(app.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                  const SizedBox(height: 4),
                                  ProviderApplicationsStatusPill(app.status),
                                ],
                              ),
                            ),
                          ]),
                          const SizedBox(height: 8),
                          _row('الموبايل', app.phone),
                          _row('الإيميل', app.email),
                          _row('المنطقة', app.place.isEmpty ? null : app.place),
                          _row('العنوان', app.address),
                          _row('اتقدم', providerApplicationsStamp(app.submittedAt)),
                          _row('عدد المحاولات', '${app.attempts}'),
                          if (!app.isPending) _row('القرار', providerApplicationsStamp(app.decidedAt)),
                          _row('اتخذ القرار', app.decidedBy),
                          _row('السبب', app.reason),
                          const SizedBox(height: 8),
                          Wrap(spacing: 8, children: [
                            if (app.phone != null)
                              OutlinedButton.icon(
                                onPressed: () => callPhone(context, app.phone!),
                                icon: const Icon(Icons.call_outlined, size: 17),
                                label: const Text('اتصال'),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => AdOwnerChatScreen(
                                  adId: 0,
                                  openPath: ApiEndpoints.wasalnyUserChat(app.userId),
                                  title: app.name,
                                  subtitle: 'طلب انضمام وصلني',
                                ),
                              )),
                              icon: const Icon(Icons.chat_outlined, size: 17),
                              label: const Text('محادثة'),
                            ),
                          ]),
                        ],
                      ),
                    ),
                    _box(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('العربية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 6),
                        _row('النوع', app.vehicleType),
                        _row('الموديل', app.vehicleModel),
                        _row('رقم اللوحة', app.vehiclePlate),
                        _row('انتهاء رخصة القيادة', _expiry(app.drivingLicenseExpiry)),
                        _row('انتهاء رخصة العربية', _expiry(app.vehicleLicenseExpiry)),
                        const SizedBox(height: 8),
                        ProviderApplicationsDocThumb(
                            label: 'صورة العربية', url: app.vehicleImageUrl, icon: Icons.directions_car, height: 170),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: ProviderApplicationsDocThumb(
                                label: 'رخصة القيادة', url: app.drivingLicenseUrl, icon: Icons.badge_outlined, height: 110),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ProviderApplicationsDocThumb(
                                label: 'رخصة العربية', url: app.vehicleLicenseUrl, icon: Icons.description_outlined, height: 110),
                          ),
                        ]),
                      ],
                    )),
                    _box(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('إثبات الشخصية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: ProviderApplicationsDocThumb(
                                label: 'البطاقة وش', url: app.idFrontUrl, icon: Icons.badge_outlined, height: 110),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ProviderApplicationsDocThumb(
                                label: 'البطاقة ضهر', url: app.idBackUrl, icon: Icons.credit_card, height: 110),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        ProviderApplicationsDocThumb(
                            label: 'الصورة الشخصية (كاميرا)',
                            url: app.selfieUrl,
                            icon: Icons.photo_camera_front_outlined,
                            height: 200),
                      ],
                    )),
                  ],
                ),
              ),
        bottomNavigationBar: app == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  child: app.isPending
                      ? ProviderApplicationsDecisionButtons(busy: _busy, onDecide: (d) => _decide(app, d))
                      : ProviderApplicationsReopenButton(busy: _busy, onTap: () => _reopen(app)),
                ),
              ),
      ),
    );
  }

  Widget _box(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: child,
      );

  Widget _row(String label, String? value) {
    if (value == null || value.trim().isEmpty || value == '—') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 130, child: Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          Expanded(child: SelectableText(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
