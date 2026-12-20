import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_application_details_screen.dart';
import 'package:barwah_app/features/wasalny_rides/data/wasalny_rides_api.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/widgets/assign_captain_sheet.dart';

/// طلبات وصلني ومشوار المطار عند مشرف وصلني: بيشوف التفاصيل كاملة وعنده زرار
/// إلغاء بس (مفيش قبول). طلب وصلني بيترفض تلقائيًا بعد ساعة وبياناته بتفضل في الأرشيف.
/// مشوار المطار مجاني ومش بيترفض تلقائي: لوحده = إلغاء بس، والمشترك بيتنشر لليوزرز في المحافظة
/// وبعد ما يكتمل المشرف بيشوف بيانات الاتنين ويقدر يشيل أي حد منه أو يلغيه.
class WasalnyRidesScreen extends StatefulWidget {
  const WasalnyRidesScreen({super.key, this.canAssignCaptain = false});

  /// الأدمن: طلب وصلني المستني بيتسند لكابتن من تفاصيله.
  final bool canAssignCaptain;

  @override
  State<WasalnyRidesScreen> createState() => _WasalnyRidesScreenState();
}

class _WasalnyRidesScreenState extends State<WasalnyRidesScreen> {
  static const _pageSize = 30;

  bool _archive = false;

  /// null = الكل، wasalny، airport
  String? _service;
  final _search = TextEditingController();
  Timer? _debounce;
  Timer? _ticker;

  List<WasalnyRide> _items = const [];
  int _total = 0;
  int _page = 1;
  int _pending = 0;
  int _archived = 0;
  WasalnyRidesStats? _stats;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
    _reload();
    // العداد التنازلي للرفض التلقائي + تحديث القائمة كل دقيقة.
    _ticker = Timer.periodic(const Duration(seconds: 30), (t) {
      if (!mounted) return;
      if (t.tick.isEven && !_archive) {
        _reload(silent: true);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        WasalnyRidesApi.rides(archive: _archive, service: _service, q: _search.text, pageSize: _pageSize),
        WasalnyRidesApi.stats(),
      ]);
      if (!mounted) return;
      final r = results[0] as WasalnyPage<WasalnyRide>;
      setState(() {
        _items = r.items;
        _total = r.total;
        _page = 1;
        _pending = r.pending;
        _archived = r.archive;
        _stats = results[1] as WasalnyRidesStats;
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent || _items.isEmpty) {
          _error = providerApplicationsServerMessage(error, 'تعذر تحميل الطلبات. اسحب للتحديث.');
        }
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _items.length >= _total) return;
    setState(() => _loadingMore = true);
    try {
      final r = await WasalnyRidesApi.rides(
        archive: _archive,
        service: _service,
        q: _search.text,
        page: _page + 1,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...r.items];
        _page++;
        _total = r.total;
        _loadingMore = false;
      });
    } on Object {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _reload);
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _cancel(WasalnyRide ride) async {
    final reason = await askWasalnyCancelReason(context, ride);
    if (reason == null || !mounted) return;
    setState(() => _busy.add(ride.id));
    try {
      final message = await WasalnyRidesApi.cancel(ride.id, reason);
      if (!mounted) return;
      _toast(message.isEmpty ? 'تم إلغاء الطلب' : message);
      await _reload(silent: true);
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, 'تعذر إلغاء الطلب'));
    }
    if (mounted) setState(() => _busy.remove(ride.id));
  }

  Future<void> _open(WasalnyRide ride) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => WasalnyRideDetailsScreen(rideId: ride.id, initial: ride, canAssignCaptain: widget.canAssignCaptain)),
    );
    if (changed == true && mounted) await _reload(silent: true);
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
            _StatsStrip(stats: _stats),
            const SizedBox(height: 12),
            _segments(),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ابحث برقم الطلب أو اسم/موبايل العميل أو العنوان',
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
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final (key, label) in const [(null, 'الكل'), ('wasalny', 'وصلني'), ('airport', 'مشوار المطار')])
                  ChoiceChip(
                    label: Text(label),
                    selected: _service == key,
                    onSelected: (_) {
                      if (_service == key) return;
                      setState(() => _service = key);
                      _reload();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _Message(icon: Icons.cloud_off_outlined, text: _error!)
            else if (_items.isEmpty)
              _Message(
                icon: _archive ? Icons.inventory_2_outlined : Icons.local_taxi_outlined,
                text: _archive ? 'مفيش طلبات في الأرشيف' : 'مفيش طلبات وصلني مستنية دلوقتي',
              )
            else ...[
              for (final ride in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: WasalnyRideCard(
                    ride: ride,
                    busy: _busy.contains(ride.id),
                    onTap: () => _open(ride),
                    onCancel: ride.isPending ? () => _cancel(ride) : null,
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
            child: Text(
              '$label ($count)',
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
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
      child: Row(children: [seg('مستنية', _pending, false), seg('الأرشيف', _archived, true)]),
    );
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.stats});

  final WasalnyRidesStats? stats;

  @override
  Widget build(BuildContext context) {
    final s = stats ?? const WasalnyRidesStats();
    Widget tile(String label, int value, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                Text('$value', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
                const SizedBox(height: 2),
                Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          tile('مستنية', s.pending, AppColors.infoDark),
          const SizedBox(width: 6),
          tile('طلبات النهارده', s.todayRequests, AppColors.textPrimary),
          const SizedBox(width: 6),
          tile('اتلغت النهارده', s.cancelledToday, AppColors.dangerDark),
        ]),
        const SizedBox(height: 6),
        Text(
          'طلبات وصلني والمطار مش بتترفض تلقائي: بتفضل مستنية لحد ما المشرف يلغيها، وبياناتها بتفضل في الأرشيف.',
          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          children: [
            Icon(icon, size: 44, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
}

/// الوقت الباقي على الرفض التلقائي، مثلاً «فاضل 42 دقيقة».
String wasalnyRemaining(DateTime? at) {
  if (at == null) return '';
  final left = at.difference(DateTime.now());
  if (left.inSeconds <= 0) return 'بيترفض تلقائيًا دلوقتي';
  if (left.inMinutes < 1) return 'فاضل أقل من دقيقة';
  return 'فاضل ${left.inMinutes} دقيقة على الرفض التلقائي';
}

({String label, Color fg, Color bg}) wasalnyStatusLook(WasalnyRide ride) => switch (ride.status) {
      'pending' when ride.stage == 'full' => (label: ride.stageAr ?? 'اكتملت', fg: AppColors.successDark, bg: AppColors.successLight),
      'pending' when ride.stage == 'awaiting_publish' =>
        (label: ride.stageAr ?? 'مستنية النشر', fg: AppColors.warningDark, bg: AppColors.warningLight),
      'pending' when ride.stageAr != null => (label: ride.stageAr!, fg: AppColors.infoDark, bg: AppColors.infoLight),
      'pending' => (label: 'مستني', fg: AppColors.infoDark, bg: AppColors.infoLight),
      'expired' => (label: ride.statusAr ?? 'ميعادها عدّى', fg: AppColors.textSecondary, bg: AppColors.surfaceMuted),
      'auto_rejected' => (label: ride.statusAr ?? 'اترفض تلقائيًا', fg: AppColors.warningDark, bg: AppColors.warningLight),
      'cancelled_by_customer' => (label: ride.statusAr ?? 'لغاه العميل', fg: AppColors.textSecondary, bg: AppColors.surfaceMuted),
      _ => (label: ride.statusAr ?? 'اتلغى', fg: AppColors.dangerDark, bg: AppColors.dangerLight),
    };

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.fg, this.bg);

  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
      );
}

String _money(double? v) => v == null ? '—' : '${v.toStringAsFixed(v % 1 == 0 ? 0 : 2)} ج.م';

class WasalnyRideCard extends StatelessWidget {
  const WasalnyRideCard({super.key, required this.ride, required this.busy, required this.onTap, this.onCancel});

  final WasalnyRide ride;
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final look = wasalnyStatusLook(ride);
    Widget line(IconData icon, String? text, {Color? color}) => text == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 16, color: color ?? AppColors.textSecondary),
                const SizedBox(width: 6),
                Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: color ?? AppColors.textPrimary))),
              ],
            ),
          );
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
                  Icon(ride.isAirport ? Icons.flight_takeoff : Icons.local_taxi_outlined, color: AppColors.ink, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${ride.title} • ${ride.code}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                  _Pill(look.label, look.fg, look.bg),
                ],
              ),
              line(Icons.person_outline, [ride.customerName, ride.customerPhone].whereType<String>().join(' • ')),
              line(Icons.trip_origin, ride.pickupAddress),
              line(Icons.place_outlined, ride.isAirport ? (ride.airportName ?? ride.deliveryAddress) : ride.deliveryAddress),
              line(
                Icons.directions_car_outlined,
                [
                  ride.option ?? ride.vehicle,
                  if (ride.distanceKm != null) '${ride.distanceKm!.toStringAsFixed(1)} كم',
                  if (ride.price != null) _money(ride.price),
                ].whereType<String>().join(' • '),
              ),
              if (ride.place.isNotEmpty) line(Icons.map_outlined, ride.place),
              if (ride.isAirport)
                line(
                  ride.isShared ? Icons.groups_outlined : Icons.person_pin_outlined,
                  [
                    ride.isShared ? 'مشتركة • ${ride.accounts} من ${ride.maxAccounts} حسابات' : 'لوحده',
                    if (ride.preferredDate != null) providerApplicationsStamp(ride.preferredDate),
                    if (ride.flightTime != null) 'الإقلاع ${ride.flightTime}',
                  ].join(' • '),
                ),
              if (ride.needsPartnerSoon)
                line(Icons.warning_amber_rounded, 'الإقلاع خلال 24 ساعة ومحدش انضم: حوّلها فردية أو الغيها',
                    color: AppColors.warningDark),
              line(Icons.schedule, 'وصل ${providerApplicationsAgo(ride.createdAt)}'),
              if (ride.isPending && ride.autoRejectAt != null)
                line(Icons.timer_outlined, wasalnyRemaining(ride.autoRejectAt), color: AppColors.warningDark)
              else if (ride.reason != null)
                line(Icons.info_outline, ride.reason, color: AppColors.textSecondary),
              if (onCancel != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.dangerDark,
                      side: BorderSide(color: AppColors.dangerDark),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: busy
                        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('إلغاء الطلب', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// سبب الإلغاء (إجباري، بيوصل للعميل). بيرجع null لو اتقفل.
///
/// الـ controller بيعيش جوه State الدايلوج نفسه ويتقفل في dispose بتاعه، بعد ما الدايلوج
/// يختفي خالص. قبل كده كان بيتقفل في whenComplete والدايلوج لسه بيقفل (أنيميشن الخروج)
/// فالـ TextField كان بيستخدم controller مقفول ويطلع خطأ «used after being disposed».
Future<String?> askWasalnyCancelReason(BuildContext context, WasalnyRide ride) {
  return showDialog<String>(
    context: context,
    builder: (_) => _CancelReasonDialog(code: ride.code),
  );
}

class _CancelReasonDialog extends StatefulWidget {
  const _CancelReasonDialog({required this.code});
  final String code;

  @override
  State<_CancelReasonDialog> createState() => _CancelReasonDialogState();
}

class _CancelReasonDialogState extends State<_CancelReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text.trim();
    return AlertDialog(
      title: Text('إلغاء ${widget.code}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'السبب هيوصل للعميل في إشعار. الطلب هيتقفل وبياناته هتفضل في الأرشيف.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            maxLength: 500,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'سبب الإلغاء', border: OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.dangerDark),
          onPressed: text.isEmpty ? null : () => Navigator.pop(context, text),
          child: const Text('إلغاء الطلب'),
        ),
      ],
    );
  }
}

/// تفاصيل الطلب كاملة: العميل، المسار، العربية، السعر، بيانات المطار، والحالة.
class WasalnyRideDetailsScreen extends StatefulWidget {
  const WasalnyRideDetailsScreen({super.key, required this.rideId, this.initial, this.canAssignCaptain = false});

  final int rideId;
  final WasalnyRide? initial;

  /// الأدمن: زرار «إسناد لكابتن» لطلب وصلني المستني (مش مشوار المطار).
  final bool canAssignCaptain;

  @override
  State<WasalnyRideDetailsScreen> createState() => _WasalnyRideDetailsScreenState();
}

class _WasalnyRideDetailsScreenState extends State<WasalnyRideDetailsScreen> {
  WasalnyRide? _ride;
  String? _error;
  bool _busy = false;
  bool _changed = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ride = widget.initial;
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final ride = await WasalnyRidesApi.ride(widget.rideId);
      if (mounted) {
        setState(() {
          _ride = ride;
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

  Future<void> _cancel(WasalnyRide ride) async {
    final reason = await askWasalnyCancelReason(context, ride);
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final message = await WasalnyRidesApi.cancel(ride.id, reason);
      if (!mounted) return;
      _changed = true;
      _toast(message.isEmpty ? 'تم إلغاء الطلب' : message);
      await _load();
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, 'تعذر إلغاء الطلب'));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _assignCaptain(WasalnyRide ride) async {
    if (!await showAssignCaptainSheet(context, rideId: ride.id) || !mounted) return;
    _changed = true;
    await _load();
  }

  Future<void> _publish(WasalnyRide ride) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('نشر ${ride.code}'),
        content: const Text('الرحلة هتظهر لليوزرز في نفس المحافظة عشان واحد منهم ينضم ليها.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('نشر الخدمة')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => WasalnyRidesApi.publish(ride.id), 'تعذر نشر الرحلة');
  }

  Future<void> _makePrivate(WasalnyRide ride) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تحويل ${ride.code} لرحلة فردية؟'),
        content: const Text('الرحلة هتتشال من الرحلات المنشورة وهتبقى لصاحبها لوحده، وهيوصله إشعار.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حوّلها فردية')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => WasalnyRidesApi.makePrivate(ride.id), 'تعذر تحويل الرحلة');
  }

  Future<void> _removePerson(WasalnyRide ride, WasalnyRidePerson person) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('شيل ${person.name ?? 'الراكب'} من الرحلة؟'),
        content: Text(
          person.isOwner
              ? 'ده صاحب الرحلة. اللي انضم هيبقى صاحبها، والرحلة هترجع تتعرض لليوزرز تاني.'
              : 'الرحلة هترجع تتعرض لليوزرز تاني لحد ما حد ينضم.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerDark),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('شيله'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => WasalnyRidesApi.removePerson(ride.id, person.userId), 'تعذر شيل الراكب');
  }

  Future<void> _run(Future<String> Function() action, String failure) async {
    setState(() => _busy = true);
    try {
      final message = await action();
      if (!mounted) return;
      _changed = true;
      _toast(message);
      await _load();
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, failure));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _map(double? lat, double? lng) async {
    if (lat == null || lng == null) return;
    await launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
        mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final ride = _ride;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          title: Text(ride == null ? 'تفاصيل الطلب' : '${ride.title} • ${ride.code}'),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
        ),
        body: ride == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : _Message(icon: Icons.cloud_off_outlined, text: _error!),
              )
            : BrandRefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
                  children: _sections(ride),
                ),
              ),
        bottomNavigationBar: ride != null && ride.isPending
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  child: Row(
                    children: [
                      if (ride.canPublish) ...[
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy ? null : () => _publish(ride),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.ink,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.campaign_outlined),
                            label: const Text('نشر الخدمة', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (widget.canAssignCaptain && !ride.isAirport) ...[
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy ? null : () => _assignCaptain(ride),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryDark,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.local_taxi_outlined),
                            label: const Text('إسناد لكابتن', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _cancel(ride),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.dangerDark,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.cancel_outlined),
                          label: const Text('إلغاء الطلب', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null,
      ),
    );
  }

  List<Widget> _sections(WasalnyRide ride) {
    final look = wasalnyStatusLook(ride);
    return [
      _Section(
        title: 'الحالة',
        trailing: _Pill(look.label, look.fg, look.bg),
        rows: [
          ('وصل', providerApplicationsStamp(ride.createdAt)),
          if (ride.isPending && ride.autoRejectAt != null) ('الرفض التلقائي', wasalnyRemaining(ride.autoRejectAt)),
          if (ride.isAirport && ride.isShared) ('الحسابات', '${ride.accounts} من ${ride.maxAccounts}'),
          if (!ride.isPending) ('اتقفل', providerApplicationsStamp(ride.closedAt)),
          ('قفله', ride.closedBy),
          ('السبب', ride.reason),
        ],
      ),
      _Section(
        title: 'العميل',
        rows: [
          ('الاسم', ride.customerName),
          ('الموبايل', ride.customerPhone),
          ('الإيميل', ride.customerEmail),
          ('المنطقة', ride.place.isEmpty ? null : ride.place),
        ],
        actions: [
          if (ride.customerPhone != null)
            OutlinedButton.icon(
              onPressed: () => callPhone(context, ride.customerPhone!),
              icon: const Icon(Icons.call_outlined, size: 17),
              label: const Text('اتصال'),
            ),
          if (ride.customerId > 0)
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => AdOwnerChatScreen(
                  adId: 0,
                  openPath: ApiEndpoints.wasalnyUserChat(ride.customerId),
                  title: ride.customerName ?? 'العميل',
                  subtitle: 'عميل ${ride.code}',
                ),
              )),
              icon: const Icon(Icons.chat_outlined, size: 17),
              label: const Text('محادثة'),
            ),
        ],
      ),
      _Section(
        title: 'المشوار',
        rows: [
          ('الخدمة', ride.title),
          ('مكان الركوب', ride.pickupAddress),
          (ride.isAirport ? 'المطار' : 'الوجهة', ride.isAirport ? (ride.airportName ?? ride.deliveryAddress) : ride.deliveryAddress),
          if (ride.isAirport) ('الاتجاه', ride.isToAirport == null ? null : (ride.isToAirport! ? 'رايح المطار' : 'جاي من المطار')),
          if (ride.isAirport) ('ميعاد الطيارة', ride.flightTime),
          ('المسافة', ride.distanceKm == null ? null : '${ride.distanceKm!.toStringAsFixed(1)} كم'),
          ('السعر التقديري', ride.price == null ? null : _money(ride.price)),
          ('نوع العربية', ride.option ?? ride.vehicle),
          ('التاريخ', ride.preferredDate == null ? null : providerApplicationsStamp(ride.preferredDate)),
          ('الوقت', ride.preferredTime),
          ('عدد الركاب', ride.passengers?.toString()),
          ('شنط', ride.luggage?.toString()),
          if (ride.isAirport) ('النوع', ride.isShared ? 'رحلة مشتركة' : 'رحلة لوحده')
          else ('مشوار مشترك', ride.isShared ? 'أيوه' : null),
          ('ملاحظات العميل', ride.description),
        ],
        actions: [
          if (ride.pickupLatitude != null)
            OutlinedButton.icon(
              onPressed: () => _map(ride.pickupLatitude, ride.pickupLongitude),
              icon: const Icon(Icons.trip_origin, size: 17),
              label: const Text('مكان الركوب على الخريطة'),
            ),
          if (ride.deliveryLatitude != null)
            OutlinedButton.icon(
              onPressed: () => _map(ride.deliveryLatitude, ride.deliveryLongitude),
              icon: const Icon(Icons.place_outlined, size: 17),
              label: const Text('الوجهة على الخريطة'),
            ),
        ],
      ),
      // مشتركة ومحدش انضملها: تتحول فردية (وفيه تنبيه لو الإقلاع خلال 24 ساعة).
      if (ride.isPending && ride.canMakePrivate)
        _Section(
          title: ride.needsPartnerSoon ? 'الإقلاع خلال 24 ساعة ومحدش انضم' : 'محدش انضم للرحلة لسه',
          rows: const [('الحل', 'حوّلها رحلة فردية لصاحبها، أو الغيها من تحت')],
          actions: [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _makePrivate(ride),
              icon: const Icon(Icons.person_pin_outlined, size: 17),
              label: const Text('حوّلها فردية'),
            ),
          ],
        ),
      // مشوار المطار المشترك: كل حساب في الرحلة ببياناته كاملة.
      if (ride.isAirport && ride.isShared)
        for (final person in ride.people)
          _Section(
            title: person.isOwner ? 'صاحب الرحلة' : 'انضم للرحلة',
            rows: [
              ('الاسم', person.name),
              ('الموبايل', person.phone),
              ('الإيميل', person.email),
              (ride.isToAirport == false ? 'رايح على' : 'هيركب من', person.address),
              ('الأفراد والشنط', person.partyText),
              ('ميعاد الطيارة', person.flightTime),
              ('انضم', person.isOwner ? null : providerApplicationsStamp(person.joinedAt)),
            ],
            actions: [
              if (person.phone != null)
                OutlinedButton.icon(
                  onPressed: () => callPhone(context, person.phone!),
                  icon: const Icon(Icons.call_outlined, size: 17),
                  label: const Text('اتصال'),
                ),
              if (person.userId > 0)
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => AdOwnerChatScreen(
                      adId: 0,
                      openPath: ApiEndpoints.wasalnyUserChat(person.userId),
                      title: person.name ?? 'الراكب',
                      subtitle: 'راكب ${ride.code}',
                    ),
                  )),
                  icon: const Icon(Icons.chat_outlined, size: 17),
                  label: const Text('محادثة'),
                ),
              if (person.latitude != null && person.longitude != null)
                OutlinedButton.icon(
                  onPressed: () => _map(person.latitude, person.longitude),
                  icon: const Icon(Icons.map_outlined, size: 17),
                  label: const Text('الخريطة'),
                ),
              if (ride.canRemovePeople)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _removePerson(ride, person),
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerDark),
                  icon: const Icon(Icons.person_remove_outlined, size: 17),
                  label: const Text('شيله من الرحلة'),
                ),
            ],
          ),
      if (ride.attachmentUrl != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: ProviderApplicationsDocThumb(label: 'مرفق', url: ride.attachmentUrl, icon: Icons.attach_file, height: 160),
        ),
    ];
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows, this.trailing, this.actions = const []});

  final String title;
  final List<(String, String?)> rows;
  final Widget? trailing;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final visible = rows.where((r) => r.$2 != null && r.$2!.trim().isNotEmpty && r.$2 != '—').toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 6),
          for (final (label, value) in visible)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                  Expanded(child: SelectableText(value!, style: const TextStyle(fontSize: 13))),
                ],
              ),
            ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: actions),
          ],
        ],
      ),
    );
  }
}
