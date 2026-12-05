import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_zone_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_action_sheets.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_map.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';

/// Courier profile (Courier.png): current trip map, actions (call, message,
/// zone, trips, suspend), current order stages + cancel trip, and the cash
/// custody (per merchant, app fees, limit bar, collect).
class CourierProfileScreen extends StatefulWidget {
  const CourierProfileScreen({super.key, required this.id, this.name = ''});
  final int id;
  final String name;

  @override
  State<CourierProfileScreen> createState() => _CourierProfileScreenState();
}

class _CourierProfileScreenState extends State<CourierProfileScreen> {
  late final _cubit = RemoteCubit<CourierProfile>(() => csRepo.courier(widget.id))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: widget.name.isEmpty ? tr(context, 'ملف المندوب', 'Courier') : widget.name,
      subtitle: tr(context, 'ملف المندوب', 'Courier profile'),
      body: OpsRemoteList<CourierProfile>(
        cubit: _cubit,
        builder: (context, c) {
          final trip = c.currentOrder;
          final points = [if (c.position != null) c.position!, if (trip?.pickup != null) trip!.pickup!, if (trip?.dropoff != null) trip!.dropoff!];
          return [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 200,
                child: Stack(children: [
                  FlutterMap(
                    options: MapOptions(initialCenter: centerOf(points), initialZoom: 13),
                    children: [
                      osmTiles(),
                      if (trip?.pickup != null && trip?.dropoff != null)
                        PolylineLayer(polylines: [
                          Polyline(points: [ll(trip!.pickup!), ll(trip.dropoff!)], strokeWidth: 3, color: AppColors.primaryDark),
                        ]),
                      MarkerLayer(markers: [
                        if (trip?.pickup != null)
                          Marker(point: ll(trip!.pickup!), width: 30, height: 30, child: Icon(Icons.storefront, color: AppColors.warningDark)),
                        if (trip?.dropoff != null)
                          Marker(point: ll(trip!.dropoff!), width: 30, height: 30, child: Icon(Icons.location_on, color: AppColors.danger)),
                        if (c.position != null)
                          Marker(
                            point: ll(c.position!),
                            width: 32,
                            height: 32,
                            child: CourierPin(color: courierStateColor(c.online ? (trip != null ? 'busy' : 'free') : 'offline'), cashRing: c.cash.total > 0),
                          ),
                      ]),
                    ],
                  ),
                  PositionedDirectional(
                    top: 8,
                    start: 8,
                    child: OpsBadge(
                      c.lastSeenAt == null
                          ? tr(context, 'مفيش موقع', 'No location')
                          : tr(context, 'آخر تحديث ${ago(context, c.lastSeenAt)}', 'Updated ${ago(context, c.lastSeenAt)}'),
                      tone: c.online ? OpsTone.success : OpsTone.neutral,
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  OpsAvatar(name: c.name, image: c.image, size: 50),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.name, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink)),
                      Text(
                        [vehicleLabel(context, c.vehicleType), c.plateNumber, c.city].where((s) => s.isNotEmpty).join(' · '),
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      Text(
                        [
                          if (c.rating != null) '★ ${c.rating!.toStringAsFixed(1)}',
                          tr(context, '${c.tripsToday} رحلة النهارده', '${c.tripsToday} trips today'),
                          if (c.zone != null) tr(context, 'النطاق: ${c.zone!.areas.join('، ')}', 'Zone: ${c.zone!.areas.join(', ')}'),
                        ].join(' · '),
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      ),
                    ]),
                  ),
                ]),
                if (c.suspension != null) ...[
                  const SizedBox(height: 10),
                  OpsNote(
                    [
                      c.suspension!.until == null
                          ? tr(context, 'موقوف لحد ما ترجّعه', 'Suspended until restored')
                          : tr(context, 'موقوف لحد ${dateOf(c.suspension!.until)}', 'Suspended until ${dateOf(c.suspension!.until)}'),
                      if (c.suspension!.afterTrip) tr(context, '(بعد الرحلة الحالية)', '(after the current trip)'),
                      c.suspension!.reason,
                    ].where((s) => s.isNotEmpty).join(' · '),
                    tone: OpsTone.danger,
                    margin: EdgeInsets.zero,
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _action(context, Icons.call_outlined, tr(context, 'اتصال', 'Call'), () => callPhone(context, c.phone)),
                  _action(context, Icons.chat_bubble_outline, tr(context, 'مراسلة', 'Message'),
                      () => openDirectChat(context, userId: c.id, title: c.name, subtitle: c.phone)),
                  if (context.can(Permission.editZones))
                    _action(context, Icons.crop_free, tr(context, 'النطاق', 'Zone'), () async {
                      if (await pushPage<bool>(context, CourierZoneScreen(courierId: c.id, name: c.name, current: c.zone, position: c.position)) == true) {
                        _cubit.load();
                      }
                    }),
                  _action(context, Icons.route_outlined, tr(context, 'الرحلات', 'Trips'), () => _showTrips(context, c)),
                  if (context.can(Permission.suspend))
                    c.suspension == null
                        ? _action(context, Icons.pause_circle_outline, tr(context, 'إيقاف', 'Suspend'), () async {
                            if (await showSuspendCourierSheet(context, courierId: c.id, name: c.name, hasActiveOrder: trip != null)) _cubit.load();
                          }, danger: true)
                        : _action(context, Icons.play_circle_outline, tr(context, 'رجّعه', 'Restore'), () async {
                            if (await perform(context, csRepo.unsuspend(c.id))) _cubit.load();
                          }),
                ]),
              ]),
            ),
            if (trip != null) _TripCard(trip: trip, courierName: c.name, onChanged: _cubit.load),
            _CashCard(courier: c, onChanged: _cubit.load),
          ];
        },
      ),
    );
  }

  Widget _action(BuildContext context, IconData icon, String label, VoidCallback onTap, {bool danger = false}) => ActionChip(
        avatar: Icon(icon, size: 18, color: danger ? AppColors.danger : AppColors.primaryDark),
        label: Text(label, style: TextStyle(color: danger ? AppColors.danger : AppColors.ink, fontWeight: FontWeight.w600)),
        onPressed: onTap,
        backgroundColor: danger ? AppColors.dangerLight : AppColors.infoLight,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  Future<void> _showTrips(BuildContext context, CourierProfile c) => showOpsSheet<void>(
        context,
        (_) => OpsSheetBody(
          title: tr(context, 'رحلات ${c.name}', '${c.name} trips'),
          icon: Icons.route_outlined,
          children: [_TripsList(courierId: c.id)],
        ),
      );
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip, required this.courierName, required this.onChanged});
  final CurrentTrip trip;
  final String courierName;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    const stages = ['picked_up', 'on_the_way', 'delivered'];
    final reached = stages.indexOf(trip.stage);
    final labels = [
      tr(context, 'استلم من التاجر', 'Picked up'),
      tr(context, 'في الطريق', 'On the way'),
      tr(context, 'تم التسليم', 'Delivered'),
    ];
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        OpsSectionTitle(tr(context, 'الطلب الحالي #${trip.id}', 'Current order #${trip.id}'),
            trailing: trip.cash > 0 ? OpsBadge(tr(context, 'كاش ${money(trip.cash)}', 'Cash ${money(trip.cash)}'), tone: OpsTone.warning) : null),
        Row(children: [
          for (var i = 0; i < stages.length; i++)
            Expanded(
              child: Column(children: [
                Container(height: 5, margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(color: i <= reached ? AppColors.success : AppColors.cardBorder, borderRadius: BorderRadius.circular(4))),
                const SizedBox(height: 4),
                Text(labels[i], style: TextStyle(fontSize: 11, color: i <= reached ? AppColors.ink : AppColors.textMuted)),
              ]),
            ),
        ]),
        const SizedBox(height: 10),
        for (final m in trip.merchants)
          Text('${m.pickedUp ? '✓' : '•'} ${m.name}', style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
        Text(tr(context, 'العميل: ${trip.customerName} · ${trip.customerPhone}', 'Customer: ${trip.customerName} · ${trip.customerPhone}'),
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
        if (trip.dropoffAddress.isNotEmpty) Text(trip.dropoffAddress, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        if (context.can(Permission.cancelTrips)) ...[
          const SizedBox(height: 10),
          OpsButton(
            label: tr(context, 'إلغاء الرحلة', 'Cancel trip'),
            kind: OpsButtonKind.danger,
            onPressed: () async {
              if (await showCancelTripSheet(context, orderId: trip.id, courierName: courierName)) onChanged();
            },
          ),
        ],
      ]),
    );
  }
}

class _CashCard extends StatelessWidget {
  const _CashCard({required this.courier, required this.onChanged});
  final CourierProfile courier;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final cash = courier.cash;
    final pct = cash.limit <= 0 ? 0.0 : (cash.total / cash.limit).clamp(0.0, 1.0);
    final barColor = pct >= 1 ? AppColors.danger : (pct * 100 >= cash.alertPercent ? AppColors.warning : AppColors.success);
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        OpsSectionTitle(tr(context, 'العهدة النقدية', 'Cash custody'),
            trailing: Text(money(cash.total), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink))),
        Text(tr(context, 'تخص التجار: ${money(cash.merchants)}', 'For merchants: ${money(cash.merchants)}'),
            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        for (final m in cash.byMerchant)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 10, top: 2),
            child: Row(children: [
              Expanded(child: Text(m.name, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary))),
              Text(money(m.amount), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            ]),
          ),
        const SizedBox(height: 6),
        Text(tr(context, 'تخص التطبيق (رسوم التوصيل): ${money(cash.app)}', 'For the app (delivery fees): ${money(cash.app)}'),
            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(tr(context, 'حد العهدة', 'Cash limit'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          Text('${money(cash.total)} / ${money(cash.limit)}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: pct, minHeight: 8, color: barColor, backgroundColor: AppColors.cardBorder),
        ),
        if (cash.stopAtLimit && pct >= 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(tr(context, 'وصل للحد: استلام طلبات الكاش واقف', 'At limit: cash orders paused'),
                style: TextStyle(fontSize: 12, color: AppColors.danger)),
          ),
        if (cash.total > 0 && context.can(Permission.manageCash)) ...[
          const SizedBox(height: 12),
          OpsButton(
            label: tr(context, 'استلام المبلغ من المندوب', 'Collect cash from courier'),
            icon: Icons.payments_outlined,
            kind: OpsButtonKind.warning,
            onPressed: () async {
              if (await showCashCollectSheet(context, courierId: courier.id, name: courier.name, cash: cash)) onChanged();
            },
          ),
        ],
      ]),
    );
  }
}

class _TripsList extends StatefulWidget {
  const _TripsList({required this.courierId});
  final int courierId;

  @override
  State<_TripsList> createState() => _TripsListState();
}

class _TripsListState extends State<_TripsList> {
  final _items = <CourierTrip>[];
  int _page = 1;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    final result = await csRepo.trips(widget.courierId, page: _page);
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.fold((f) => _error = f.message, (r) {
        _items.addAll(r.items);
        _hasMore = r.hasMore;
        _page++;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _items.isEmpty) return OpsNote(_error!, tone: OpsTone.danger);
    return Column(children: [
      if (!_loading && _items.isEmpty) OpsEmpty(icon: Icons.route_outlined, text: tr(context, 'مفيش رحلات', 'No trips')),
      for (final t in _items)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('#${t.id} · ${money(t.total)}${t.cash ? tr(context, ' · كاش', ' · cash') : ''}'),
          subtitle: Text([dateOf(t.createdAt), timeOf(t.createdAt), t.dropoffAddress].where((s) => s.isNotEmpty).join(' · ')),
          trailing: OpsBadge(t.status),
        ),
      if (_loading) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()),
      if (!_loading && _hasMore && _items.isNotEmpty)
        TextButton(onPressed: _more, child: Text(tr(context, 'المزيد', 'More'))),
    ]);
  }
}
