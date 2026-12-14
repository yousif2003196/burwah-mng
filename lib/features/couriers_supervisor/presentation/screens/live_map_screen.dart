import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart' show CodOrderDetailsScreen;
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_messages_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_profile_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/stale_orders_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/assign_courier_tile.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_clusters.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_map.dart';

/// Live tracking (LiveMap.png): courier positions colored by state, a
/// couriers / hotspots / coverage toggle (uncovered areas in dashed red), a
/// city filter, and a bottom sheet with counters and the courier list.
/// Couriers close together on screen are grouped into one bubble with their
/// count (tap to zoom in); the hotspots view shows where online couriers are
/// concentrated. Positions refresh every 15 seconds while the tab is open.
///
/// Every open order is on the map too, colored by category (no courier yet,
/// cash awaiting approval, with a courier, stale), each category with its own
/// layer in the layers sheet. Tapping a busy courier draws its trip
/// (courier → store → customer); tapping an order shows its details with an
/// «إسناد» button for unassigned orders.
class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  int? _cityId;
  /// 0 = couriers, 1 = hotspots (where couriers are concentrated), 2 = coverage.
  int _view = 0;
  bool get _coverage => _view == 2;
  bool get _hotspots => _view == 1;
  /// Rounded map zoom: marker groups are rebuilt only when it changes.
  double _zoom = 12;
  /// Couriers closer than this many screen pixels are drawn as one bubble.
  static const double _groupPx = 48;
  /// Online couriers within this distance of each other form one hotspot.
  static const double _hotspotKm = 1.5;
  /// Coverage radius of an online courier: same 5 km the server uses for «uncovered areas».
  static const double _coverKm = 5;
  final _map = MapController();
  bool _centered = false;
  /// Visible layers (the layers sheet). Routes: every busy courier's trip;
  /// off = only the tapped courier's.
  final Set<_Layer> _layers = {..._Layer.values}..remove(_Layer.routes);
  /// The busy courier whose trip is drawn (tapped marker).
  int? _routeCourierId;
  bool _on(_Layer layer) => _layers.contains(layer);
  late final _cubit = RemoteCubit<LiveSnapshot>(() => csRepo.live(cityId: _cityId))..load();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _cubit.load());
  }

  @override
  void dispose() {
    _timer.cancel();
    _cubit.close();
    super.dispose();
  }

  void _setCity(int? id) {
    setState(() {
      _cityId = id;
      _centered = false;
    });
    _cubit.reloadWith(() => csRepo.live(cityId: id));
  }

  /// Couriers that count for hotspots and coverage: online and not suspended.
  static List<LiveCourier> _active(List<LiveCourier> positioned) =>
      positioned.where((c) => c.online && c.state != 'suspended').toList();

  /// Switches the couriers / hotspots / coverage view and moves the camera to
  /// what that view shows, so the change is visible even when it is off screen.
  void _setView(int view) {
    if (view == _view) return;
    setState(() => _view = view);
    final data = _cubit.data;
    if (data == null) return;
    final positioned = data.couriers.where((c) => c.position != null).toList();
    final points = switch (view) {
      1 => [for (final h in clusterCouriers(_active(positioned), _hotspotKm)) ll(h.center)],
      2 => [
          for (final c in _active(positioned)) ll(c.position!),
          for (final u in data.uncovered) ll(u.center),
        ],
      _ => [for (final c in positioned) ll(c.position!)],
    };
    if (points.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _fit(points));
  }

  void _onCamera(MapCamera camera, bool _) {
    final z = camera.zoom.roundToDouble();
    if (z == _zoom) return;
    // The map can report its camera while it is being built: update after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && z != _zoom) setState(() => _zoom = z);
    });
  }

  /// Groups for the markers at the current zoom (none past street level).
  List<CourierCluster> _markerGroups(List<LiveCourier> positioned) {
    if (positioned.isEmpty) return const [];
    if (_zoom >= 17) return [for (final c in positioned) CourierCluster([c], c.position!)];
    final lat = positioned.first.position!.lat;
    return clusterCouriers(positioned, metersPerPixel(lat, _zoom) * _groupPx / 1000);
  }

  /// Fits the camera on every courier and uncovered area, so a supervisor
  /// (or an admin seeing the whole country) gets all the groups on screen
  /// instead of zoom 13 around their average point (often an empty desert).
  void _fit(List<LatLng> points) {
    if (points.isEmpty) return;
    try {
      if (points.length == 1) {
        _map.move(points.first, 14);
      } else {
        _map.fitCamera(CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.fromLTRB(40, 190, 40, 280),
          maxZoom: 15,
        ));
      }
    } catch (_) {}
  }

  void _showUncovered(UncoveredArea u) {
    // Same order as its pin: show the details sheet (with «إسناد»).
    final order = _cubit.data?.orders.where((o) => o.id == u.orderId).firstOrNull;
    if (order != null) {
      _showOrder(order);
      return;
    }
    final where = [u.pickupName, u.city].where((s) => s.trim().isNotEmpty).join(' · ');
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(tr(
        context,
        'طلب #${u.orderId}${where.isEmpty ? '' : ' · $where'} · مستني ${u.waitingMinutes} دقيقة ومفيش مندوب متصل على بعد 5 كم${u.stale ? ' (متأخر)' : ''}',
        'Order #${u.orderId}${where.isEmpty ? '' : ' · $where'} · waiting ${u.waitingMinutes} min, no online courier within 5 km${u.stale ? ' (stale)' : ''}',
      )),
    ));
  }

  void _focus(GeoPoint p, double zoom) {
    try {
      _map.move(ll(p), zoom);
    } catch (_) {}
  }

  /// A tapped bubble: zoom in on it, or list its couriers when already close.
  void _openGroup(CourierCluster g) {
    if (g.count == 1) {
      _tapCourier(g.couriers.first);
      return;
    }
    if (_zoom < 16) {
      _focus(g.center, math.min(17, _zoom + 2));
      return;
    }
    _showGroup(g);
  }

  void _showGroup(CourierCluster g) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            children: [
              Text(tr(context, '${g.count} مندوب في المكان ده', '${g.count} couriers here'),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink)),
              const SizedBox(height: 4),
              Text(_groupSummary(g), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              for (final c in g.couriers)
                _CourierRow(
                  courier: c,
                  onTap: () {
                    Navigator.of(sheet).pop();
                    _open(c);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _groupSummary(CourierCluster g) {
    final offline = g.count - g.online;
    return tr(
      context,
      [
        '${g.free} فاضي',
        '${g.busy} معاه طلب',
        if (g.online - g.free - g.busy > 0) '${g.online - g.free - g.busy} معاه فلوس/متعلّق',
        if (offline > 0) '$offline أوفلاين',
      ].join(' · '),
      [
        '${g.free} free',
        '${g.busy} on trip',
        if (g.online - g.free - g.busy > 0) '${g.online - g.free - g.busy} cash/suspended',
        if (offline > 0) '$offline offline',
      ].join(' · '),
    );
  }

  /// The city most of the group's couriers belong to.
  static String _groupCity(CourierCluster g) {
    final counts = <String, int>{};
    for (final c in g.couriers) {
      if (c.city.trim().isNotEmpty) counts[c.city] = (counts[c.city] ?? 0) + 1;
    }
    if (counts.isEmpty) return '';
    return (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }

  Future<void> _open(LiveCourier c) async {
    await pushPage<void>(context, CourierProfileScreen(id: c.id, name: c.name));
    _cubit.load();
  }

  /// A busy courier: draw its trip and show it; anyone else: the profile.
  void _tapCourier(LiveCourier c) {
    if (c.route == null) {
      _open(c);
      return;
    }
    setState(() => _routeCourierId = c.id);
    _showRoute(c);
  }

  void _showRoute(LiveCourier c) {
    final r = c.route!;
    showOpsSheet<void>(
      context,
      (sheet) => OpsSheetBody(
        title: c.name,
        subtitle: r.toPickup
            ? tr(sheet, 'رايح يستلم من المحل · طلب #${r.orderId}', 'Heading to the store · order #${r.orderId}')
            : tr(sheet, 'استلم ورايح للعميل · طلب #${r.orderId}', 'Picked up, heading to the customer · order #${r.orderId}'),
        icon: r.toPickup ? Icons.storefront_outlined : Icons.delivery_dining,
        iconTone: OpsTone.dark,
        children: [
          OpsInfo(tr(sheet, 'الاستلام من', 'Pickup'), r.pickupName),
          const SizedBox(height: 10),
          OpsInfo(tr(sheet, 'التسليم في', 'Drop-off'), r.dropoffAddress),
          if (r.pickup == null || r.dropoff == null) ...[
            const SizedBox(height: 10),
            Text(
              tr(sheet, 'مكان الاستلام أو التسليم مش متسجل، فالمسار ناقص.', 'Pickup or drop-off location is missing, so the route is partial.'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ],
        actions: [
          OpsButton(
            label: tr(sheet, 'ملف المندوب', 'Courier profile'),
            icon: Icons.person_outline,
            onPressed: () {
              Navigator.pop(sheet);
              _open(c);
            },
          ),
        ],
      ),
    );
  }

  void _showOrder(LiveOrder o) {
    final kind = _orderKind(o);
    final canAssign = o.unassigned && context.can(Permission.assignOrders);
    showOpsSheet<void>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'طلب #${o.id}', 'Order #${o.id}'),
        subtitle: _orderKindLabel(sheet, kind),
        icon: _orderIcon(kind),
        iconTone: switch (kind) {
          'stale' => OpsTone.warning,
          'cod_pending' => OpsTone.info,
          'in_progress' || 'assigned' => OpsTone.dark,
          _ => OpsTone.info,
        },
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (o.uncovered) OpsBadge(tr(sheet, 'مفيش مندوب على بعد 5 كم', 'No courier within 5 km'), tone: OpsTone.danger),
            if (o.isCash) OpsBadge(tr(sheet, 'كاش', 'Cash'), tone: OpsTone.warning, icon: Icons.payments_outlined),
          ]),
          const SizedBox(height: 12),
          OpsInfo(tr(sheet, 'الاستلام من', 'Pickup'), [o.pickupName, o.city].where((s) => s.trim().isNotEmpty).join(' · ')),
          const SizedBox(height: 10),
          OpsInfo(o.unassigned || o.category == 'cod_pending' ? tr(sheet, 'مستني من', 'Waiting for') : tr(sheet, 'من وقت الطلب', 'Since ordered'),
              _waitText(sheet, o.waitingMinutes)),
          if (!o.unassigned && o.category != 'cod_pending') ...[
            const SizedBox(height: 10),
            OpsInfo(tr(sheet, 'المندوب', 'Courier'), o.courierName),
          ],
          if (o.dropoffAddress.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            OpsInfo(tr(sheet, 'التسليم في', 'Drop-off'), o.dropoffAddress),
          ],
        ],
        actions: [
          if (canAssign)
            OpsButton(
              label: tr(sheet, 'إسناد', 'Assign'),
              icon: Icons.two_wheeler,
              onPressed: () {
                Navigator.pop(sheet);
                _assignOrder(o);
              },
            ),
          if (o.stale)
            OpsButton(
              label: tr(sheet, 'الطلبات المتأخرة', 'Stale orders'),
              icon: Icons.schedule,
              kind: OpsButtonKind.outline,
              onPressed: () {
                Navigator.pop(sheet);
                _push(const StaleOrdersScreen());
              },
            ),
          if (o.category == 'cod_pending')
            OpsButton(
              label: tr(sheet, 'مراجعة الطلب', 'Review order'),
              icon: Icons.fact_check_outlined,
              onPressed: () {
                Navigator.pop(sheet);
                _push(CodOrderDetailsScreen(orderId: o.id));
              },
            ),
          if (o.courierId != null)
            OpsButton(
              label: tr(sheet, 'ملف المندوب', 'Courier profile'),
              icon: Icons.person_outline,
              kind: OpsButtonKind.outline,
              onPressed: () {
                Navigator.pop(sheet);
                _push(CourierProfileScreen(id: o.courierId!, name: o.courierName));
              },
            ),
        ],
      ),
    );
  }

  /// Orders sharing one pickup point (same store): one marker, ~10 m apart at most.
  static List<List<LiveOrder>> _ordersByPickup(List<LiveOrder> orders) {
    final groups = <String, List<LiveOrder>>{};
    for (final o in orders) {
      final p = o.pickup!;
      (groups['${p.lat.toStringAsFixed(4)},${p.lng.toStringAsFixed(4)}'] ??= []).add(o);
    }
    return groups.values.toList();
  }

  /// The orders of one pickup point: the order itself, or a list to pick from.
  void _openOrders(List<LiveOrder> orders) {
    if (orders.length == 1) {
      _showOrder(orders.first);
      return;
    }
    showOpsSheet<void>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, '${orders.length} طلبات في نفس المكان', '${orders.length} orders at this place'),
        subtitle: orders.first.pickupName,
        icon: Icons.storefront_outlined,
        children: [
          for (final o in orders)
            OpsCard(
              onTap: () {
                Navigator.pop(sheet);
                _showOrder(o);
              },
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                SizedBox(width: 28, height: 28, child: _OrderPin(kind: _orderKind(o))),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(sheet, 'طلب #${o.id}', 'Order #${o.id}'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                    Text('${_orderKindLabel(sheet, _orderKind(o))} · ${_waitText(sheet, o.waitingMinutes)}',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                  ]),
                ),
              ]),
            ),
        ],
      ),
    );
  }

  Future<void> _assignOrder(LiveOrder o) async {
    if (await showAssignCourierSheet(context, o.id, cash: o.isCash)) _cubit.load();
  }

  Future<void> _push(Widget page) async {
    await pushPage<void>(context, page);
    _cubit.load();
  }

  /// The layers sheet: toggles for couriers, each order category, uncovered areas and routes.
  void _showLayers() {
    showOpsSheet<void>(
      context,
      (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          Widget toggle(_Layer layer) => SwitchListTile.adaptive(
                value: _on(layer),
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: _LayerSwatch(layer: layer),
                title: Text(_layerLabel(sheet, layer), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                subtitle: Text(_layerHint(sheet, layer), style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                onChanged: (v) {
                  setState(() => v ? _layers.add(layer) : _layers.remove(layer));
                  setSheet(() {});
                },
              );
          return OpsSheetBody(
            title: tr(sheet, 'طبقات الخريطة', 'Map layers'),
            subtitle: tr(sheet, 'اختار اللي يظهر على الخريطة', 'Choose what shows on the map'),
            icon: Icons.layers_outlined,
            children: [for (final l in _Layer.values) toggle(l)],
          );
        },
      ),
    );
  }

  static String _waitText(BuildContext context, int minutes) {
    if (minutes < 60) return tr(context, '$minutes دقيقة', '$minutes min');
    final h = minutes ~/ 60, m = minutes % 60;
    return m == 0 ? tr(context, '$h ساعة', '$h h') : tr(context, '$h ساعة و$m دقيقة', '$h h $m min');
  }

  /// Polylines for a busy courier's trip: the leg it is on (solid) and the
  /// rest (dashed). Straight lines, no routing service.
  static List<Polyline> _routeLines(LiveCourier c) {
    final r = c.route!;
    final here = ll(c.position!);
    final pickup = r.pickup == null ? null : ll(r.pickup!);
    final dropoff = r.dropoff == null ? null : ll(r.dropoff!);
    final dashed = StrokePattern.dashed(segments: const [10, 6]);
    return [
      if (r.toPickup && pickup != null) ...[
        Polyline(points: [here, pickup], color: _routeColor, strokeWidth: 4),
        if (dropoff != null) Polyline(points: [pickup, dropoff], color: _routeColor.withValues(alpha: 0.5), strokeWidth: 3, pattern: dashed),
      ] else if (dropoff != null) ...[
        if (pickup != null) Polyline(points: [pickup, here], color: AppColors.textMuted, strokeWidth: 2.5, pattern: dashed),
        Polyline(points: [here, dropoff], color: _routeColor, strokeWidth: 4),
      ] else if (pickup != null)
        Polyline(points: [here, pickup], color: _routeColor, strokeWidth: 4),
    ];
  }

  /// Same navy as a busy courier pin.
  static Color get _routeColor => AppColors.primaryDark;

  /// What the hotspots / coverage view shows, or why it looks empty.
  String? _viewNote(BuildContext context, List<LiveCourier> positioned, List<CourierCluster> hotspots) {
    final online = _active(positioned).length;
    if (_hotspots) {
      return hotspots.isEmpty
          ? tr(context, 'مفيش مناديب أونلاين دلوقتي، فمفيش تمركزات تظهر. التمركزات بتتحسب من المناديب الأونلاين بس.',
              'No couriers online now, so there are no hotspots. Hotspots count online couriers only.')
          : null;
    }
    if (_coverage) {
      return online == 0
          ? tr(context, 'مفيش مندوب أونلاين دلوقتي، فكل الطلبات مكشوفة. الدواير الخضرا بتظهر حوالين كل مندوب أونلاين (5 كم).',
              'No courier online now, so every order is uncovered. Green circles show 5 km around each online courier.')
          : null;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<RemoteState<LiveSnapshot>>(
      stream: _cubit.stream,
      initialData: _cubit.state,
      builder: (context, snap) {
        final state = snap.data;
        final data = _cubit.data;
        if (data == null) {
          return state is RemoteFailed<LiveSnapshot>
              ? OpsErrorView(message: state.message, onRetry: _cubit.load)
              : const Center(child: CircularProgressIndicator());
        }
        final positioned = data.couriers.where((c) => c.position != null).toList();
        // Hotspots: online, not suspended couriers grouped by distance.
        final hotspots = _hotspots
            ? clusterCouriers(_active(positioned), _hotspotKm)
            : const <CourierCluster>[];
        final maxHot = hotspots.isEmpty ? 1 : hotspots.first.count;
        final mapOrders = data.orders.where((o) => o.pickup != null).toList();
        final shownOrders = mapOrders.where((o) => _on(_orderLayer(o))).toList();
        final uncovered = _on(_Layer.uncovered) ? data.uncovered : const <UncoveredArea>[];
        // Trips: every busy courier with the routes layer, else only the tapped one.
        final routed = positioned.where((c) => c.route != null && (_on(_Layer.routes) || c.id == _routeCourierId)).toList();
        if (!_centered && (positioned.isNotEmpty || data.uncovered.isNotEmpty || mapOrders.isNotEmpty)) {
          _centered = true;
          final points = [
            for (final c in positioned) ll(c.position!),
            for (final u in data.uncovered) ll(u.center),
            for (final o in mapOrders) ll(o.pickup!),
          ];
          WidgetsBinding.instance.addPostFrameCallback((_) => _fit(points));
        }
        return Stack(children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: centerOf([
                  ...positioned.map((c) => c.position!),
                  ...data.uncovered.map((u) => u.center),
                  ...mapOrders.map((o) => o.pickup!),
                ]),
                initialZoom: 12,
                onPositionChanged: _onCamera,
                // A tap on the map itself hides the tapped courier's trip.
                onTap: (_, __) {
                  if (_routeCourierId != null) setState(() => _routeCourierId = null);
                },
              ),
              children: [
                osmTiles(),
                // Coverage: what every online courier covers (5 km, like the server's uncovered rule).
                if (_coverage)
                  CircleLayer(circles: [
                    for (final c in _active(positioned))
                      CircleMarker(
                        point: ll(c.position!),
                        radius: _coverKm * 1000,
                        useRadiusInMeter: true,
                        color: AppColors.success.withValues(alpha: 0.10),
                        borderColor: AppColors.success.withValues(alpha: 0.55),
                        borderStrokeWidth: 1.5,
                      ),
                  ]),
                // Uncovered areas (open orders with no online courier within 5 km), in every view like LiveMap.png.
                if (uncovered.isNotEmpty)
                  PolygonLayer(polygons: [
                    for (final u in uncovered)
                      Polygon(
                        points: _circlePoints(u.center, u.radiusKm),
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderColor: AppColors.danger,
                        borderStrokeWidth: 2,
                        pattern: StrokePattern.dashed(segments: const [10, 6]),
                      ),
                  ]),
                if (routed.isNotEmpty) PolylineLayer(polylines: [for (final c in routed) ..._routeLines(c)]),
                // Orders at their pickup point, colored by category.
                if (shownOrders.isNotEmpty)
                  MarkerLayer(markers: [
                    for (final g in _ordersByPickup(shownOrders))
                      Marker(
                        point: ll(g.first.pickup!),
                        width: 28,
                        height: 28,
                        child: GestureDetector(
                          onTap: () => _openOrders(g),
                          child: _OrderPin(kind: _orderKind(g.first), count: g.length),
                        ),
                      ),
                  ]),
                if (routed.isNotEmpty)
                  MarkerLayer(markers: [
                    for (final c in routed) ...[
                      if (c.route!.pickup != null)
                        Marker(
                          point: ll(c.route!.pickup!),
                          width: 30,
                          height: 30,
                          child: _EndPin(icon: Icons.storefront, color: c.route!.toPickup ? _routeColor : AppColors.textMuted),
                        ),
                      if (c.route!.dropoff != null)
                        Marker(
                          point: ll(c.route!.dropoff!),
                          width: 30,
                          height: 30,
                          child: _EndPin(icon: Icons.flag, color: AppColors.success),
                        ),
                    ],
                  ]),
                if (uncovered.isNotEmpty)
                  MarkerLayer(markers: [
                    for (final u in uncovered)
                      // Above the point, so the order's own pin stays visible and tappable.
                      Marker(
                        point: ll(u.center),
                        alignment: const Alignment(0, -2),
                        width: _zoom >= 11 ? 150 : 26,
                        height: _zoom >= 11 ? 34 : 26,
                        child: GestureDetector(
                          onTap: () => _showUncovered(u),
                          child: _zoom >= 11 ? _UncoveredLabel(area: u) : const _UncoveredDot(),
                        ),
                      ),
                  ]),
                if (_hotspots) ...[
                  CircleLayer(circles: [
                    for (final h in hotspots)
                      CircleMarker(
                        point: ll(h.center),
                        radius: math.max(400, h.spreadKm * 1000 + 300),
                        useRadiusInMeter: true,
                        color: _heat(h.count, maxHot).withValues(alpha: 0.22),
                        borderColor: _heat(h.count, maxHot),
                        borderStrokeWidth: 1.5,
                      ),
                  ]),
                  MarkerLayer(markers: [
                    for (final h in hotspots)
                      Marker(
                        point: ll(h.center),
                        width: 46,
                        height: 46,
                        child: GestureDetector(
                          onTap: () => _showGroup(h),
                          child: _CountBubble(count: h.count, color: _heat(h.count, maxHot)),
                        ),
                      ),
                  ]),
                ] else if (_on(_Layer.couriers))
                  MarkerLayer(markers: [
                    for (final g in _markerGroups(positioned))
                      g.count == 1
                          ? Marker(
                              point: ll(g.couriers.first.position!),
                              width: 34,
                              height: 34,
                              child: GestureDetector(
                                onTap: () => _tapCourier(g.couriers.first),
                                child: CourierPin(
                                  color: courierStateColor(g.couriers.first.online ? g.couriers.first.state : 'offline'),
                                  cashRing: g.couriers.first.cashInHand > 0,
                                ),
                              ),
                            )
                          : Marker(
                              point: ll(g.center),
                              width: 44,
                              height: 44,
                              child: GestureDetector(
                                onTap: () => _openGroup(g),
                                child: _CountBubble(
                                  count: g.count,
                                  color: g.free > 0
                                      ? courierStateColor('free')
                                      : g.online > 0
                                          ? courierStateColor('busy')
                                          : courierStateColor('offline'),
                                ),
                              ),
                            ),
                  ]),
              ],
            ),
          ),
          PositionedDirectional(
            top: 10,
            start: 12,
            end: 12,
            child: Column(children: [
              OpsSegmented(
                labels: [tr(context, 'المناديب', 'Couriers'), tr(context, 'التمركزات', 'Hotspots'), tr(context, 'التغطية', 'Coverage')],
                index: _view,
                onChanged: _setView,
              ),
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: _MapLegend(
                      couriers: _view == 0 && _on(_Layer.couriers),
                      layers: [for (final l in _orderLayers) if (_on(l)) l],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _LayersButton(hidden: _Layer.values.where((l) => l != _Layer.routes && !_on(l)).length, onTap: _showLayers),
              ]),
              if (_viewNote(context, positioned, hotspots) case final note?) ...[
                const SizedBox(height: 8),
                OpsNote(note, tone: OpsTone.warning, margin: EdgeInsets.zero),
              ],
              const SizedBox(height: 8),
              if (data.cities.length > 1)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    OpsPill(label: tr(context, 'كل المناطق', 'All areas'), selected: _cityId == null, onTap: () => _setCity(null)),
                    for (final c in data.cities)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 6),
                        child: OpsPill(
                          label: isArabic(context) ? c.name : c.nameEn,
                          selected: _cityId == c.id,
                          onTap: () => _setCity(c.id),
                        ),
                      ),
                  ]),
                ),
            ]),
          ),
          if (state is RemoteLoaded<LiveSnapshot> && state.refreshing)
            const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 2)),
          DraggableScrollableSheet(
            initialChildSize: 0.3,
            minChildSize: 0.16,
            maxChildSize: 0.85,
            builder: (context, scroll) => Container(
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 16)],
              ),
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(14, 8, 14, kOpsBottomGap),
                children: [
                  Center(
                    child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.cardBorder, borderRadius: BorderRadius.circular(4))),
                  ),
                  const SizedBox(height: 10),
                  OpsStatsRow(tiles: [
                    OpsStatTile(value: '${data.free}', label: tr(context, 'فاضي', 'Free'), color: AppColors.success),
                    OpsStatTile(value: '${data.busy}', label: tr(context, 'معاه طلب', 'On trip'), color: AppColors.primaryDark),
                    OpsStatTile(value: '${data.withCash}', label: tr(context, 'معاه فلوس', 'With cash'), color: AppColors.warningDark),
                    OpsStatTile(value: '${data.uncoveredAreas}', label: tr(context, 'مناطق مكشوفة', 'Uncovered'), color: AppColors.danger,
                        onTap: () => _setView(2)),
                  ]),
                  const SizedBox(height: 8),
                  // Orders by category: a tap brings the layer back if it was hidden.
                  OpsStatsRow(tiles: [
                    OpsStatTile(value: '${data.openOrders}', label: tr(context, 'من غير مندوب', 'Unassigned'), color: _orderColor('open'),
                        onTap: () => setState(() => _layers.add(_Layer.open))),
                    OpsStatTile(value: '${data.codPending}', label: tr(context, 'كاش مستني', 'COD pending'), color: _orderColor('cod_pending'),
                        onTap: () => setState(() => _layers.add(_Layer.cod))),
                    OpsStatTile(value: '${data.assignedOrders + data.inProgressOrders}', label: tr(context, 'مع مندوب', 'With courier'),
                        color: _orderColor('in_progress'), onTap: () => setState(() => _layers.add(_Layer.inProgress))),
                    OpsStatTile(value: '${data.staleOrders}', label: tr(context, 'متأخرة', 'Stale'), color: _orderColor('stale'),
                        onTap: () => setState(() => _layers.add(_Layer.stale))),
                  ]),
                  if (data.ordersTruncated) ...[
                    const SizedBox(height: 6),
                    Text(tr(context, 'الخريطة بتعرض أول 500 طلب بس.', 'The map shows the first 500 orders only.'),
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                  ],
                  const SizedBox(height: 10),
                  if (context.can(Permission.broadcast))
                    OpsButton(
                      label: tr(context, 'بث إشعار', 'Broadcast'),
                      icon: Icons.campaign_outlined,
                      kind: OpsButtonKind.tonal,
                      onPressed: () => pushPage<void>(context, CourierMessagesScreen(cityId: _cityId)),
                    ),
                  if (_hotspots) ...[
                    const SizedBox(height: 10),
                    OpsSectionTitle(tr(context, 'أماكن تمركز المناديب', 'Where couriers are concentrated')),
                    if (hotspots.isEmpty)
                      OpsEmpty(icon: Icons.location_off_outlined, text: tr(context, 'مفيش مناديب أونلاين دلوقتي', 'No couriers online now')),
                    for (final h in hotspots.take(8))
                      OpsCard(
                        onTap: () => _focus(h.center, 15),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Row(children: [
                          _CountBubble(count: h.count, color: _heat(h.count, maxHot), size: 38),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                [_groupCity(h), tr(context, '${h.count} مندوب', '${h.count} couriers')].where((s) => s.isNotEmpty).join(' · '),
                                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                              ),
                              Text(_groupSummary(h), style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                            ]),
                          ),
                          Icon(Icons.my_location, size: 18, color: AppColors.textMuted),
                        ]),
                      ),
                  ],
                  const SizedBox(height: 10),
                  if (data.updatedAt != null)
                    Text(tr(context, 'آخر تحديث ${timeOf(data.updatedAt!.toLocal())}', 'Updated ${timeOf(data.updatedAt!.toLocal())}'),
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                  if (data.couriers.isEmpty)
                    OpsEmpty(icon: Icons.two_wheeler, text: tr(context, 'مفيش مناديب في المنطقة دي', 'No couriers in this area')),
                  for (final c in data.couriers) _CourierRow(courier: c, onTap: () => _open(c)),
                ],
              ),
            ),
          ),
        ]);
      },
    );
  }

  /// Hotspot color: from light orange (few couriers) to deep red (the busiest spot).
  static Color _heat(int count, int max) {
    final t = max <= 1 ? 1.0 : ((count - 1) / (max - 1)).clamp(0.0, 1.0);
    return Color.lerp(const Color(0xFFF5A623), const Color(0xFFD0021B), t)!;
  }

  /// A circle as polygon points so it can have a dashed border.
  static List<LatLng> _circlePoints(GeoPoint center, double radiusKm) {
    const steps = 36;
    final r = radiusKm <= 0 ? 1.0 : radiusKm;
    final latDeg = r / 110.574;
    final lngDeg = r / (111.320 * math.cos(center.lat * math.pi / 180));
    return [
      for (var i = 0; i < steps; i++)
        LatLng(center.lat + latDeg * math.sin(i * 2 * math.pi / steps), center.lng + lngDeg * math.cos(i * 2 * math.pi / steps)),
    ];
  }
}

class _CourierRow extends StatelessWidget {
  const _CourierRow({required this.courier, required this.onTap});
  final LiveCourier courier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = courier;
    final state = c.online ? c.state : 'offline';
    return OpsCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        OpsAvatar(name: c.name, image: c.image, size: 40, dot: courierStateColor(state)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            Text(
              [vehicleLabel(context, c.vehicleType), c.city, if (c.activeOrderId != null) '#${c.activeOrderId}'].where((s) => s.isNotEmpty).join(' · '),
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            ),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          OpsBadge(courierStateLabel(context, state), tone: switch (state) {
            'free' => OpsTone.success,
            'busy' => OpsTone.dark,
            'cash' => OpsTone.warning,
            'suspended' => OpsTone.danger,
            _ => OpsTone.neutral,
          }),
          if (c.cashInHand > 0)
            Text(money(c.cashInHand), style: TextStyle(fontSize: 11.5, color: AppColors.warningDark, fontWeight: FontWeight.w700)),
        ]),
      ]),
    );
  }
}

/// A round bubble with a number: a group of couriers or a hotspot.
class _CountBubble extends StatelessWidget {
  const _CountBubble({required this.count, required this.color, this.size});
  final int count;
  final Color color;
  final double? size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
    );
  }
}

/// Courier state colors, the visible order layers and the uncovered-area mark.
class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.couriers, required this.layers});

  /// Show the courier states (couriers view with the couriers layer on).
  final bool couriers;

  /// Visible order / uncovered layers, in [_orderLayers] order.
  final List<_Layer> layers;

  @override
  Widget build(BuildContext context) {
    Widget dot(Color color, String label, {bool ring = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: ring ? Border.all(color: const Color(0xFFF59E0B), width: 2.5) : null,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.ink))),
        ]);
    Widget layer(_Layer l) => Row(mainAxisSize: MainAxisSize.min, children: [
          _LayerSwatch(layer: l, size: 14),
          const SizedBox(width: 6),
          Flexible(child: Text(_layerLabel(context, l), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.ink))),
        ]);
    final items = [
      if (couriers) ...[
        dot(courierStateColor('free'), tr(context, 'فاضي', 'Free')),
        dot(courierStateColor('busy'), tr(context, 'معاه طلب', 'On trip')),
        dot(courierStateColor('busy'), tr(context, 'معاه فلوس', 'With cash'), ring: true),
        dot(courierStateColor('offline'), tr(context, 'غير متصل', 'Offline')),
      ],
      for (final l in layers) layer(l),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 8)],
      ),
      child: Wrap(spacing: 10, runSpacing: 4, children: items),
    );
  }
}

/// Map layers the supervisor can toggle.
enum _Layer { couriers, open, cod, inProgress, uncovered, stale, routes }

/// Layers listed in the legend (order categories, uncovered, stale).
const _orderLayers = [_Layer.open, _Layer.cod, _Layer.inProgress, _Layer.stale, _Layer.uncovered];

/// The marker kind of an order: its category, or `stale` for an unassigned order past two hours.
String _orderKind(LiveOrder o) => o.unassigned && o.stale ? 'stale' : o.category;

_Layer _orderLayer(LiveOrder o) => switch (_orderKind(o)) {
      'stale' => _Layer.stale,
      'cod_pending' => _Layer.cod,
      'assigned' || 'in_progress' => _Layer.inProgress,
      _ => _Layer.open,
    };

Color _orderColor(String kind) => switch (kind) {
      'stale' => AppColors.warningDark,
      'cod_pending' => AppColors.purple,
      'assigned' => AppColors.successDark,
      'in_progress' => AppColors.primaryDark,
      _ => AppColors.info,
    };

IconData _orderIcon(String kind) => switch (kind) {
      'stale' => Icons.schedule,
      'cod_pending' => Icons.payments_outlined,
      'assigned' => Icons.storefront_outlined,
      'in_progress' => Icons.delivery_dining,
      _ => Icons.inventory_2_outlined,
    };

String _orderKindLabel(BuildContext context, String kind) => switch (kind) {
      'stale' => tr(context, 'متأخر (عدّى ساعتين من غير مندوب)', 'Stale (2 hours without a courier)'),
      'cod_pending' => tr(context, 'كاش مستني موافقة المشرف', 'Cash awaiting approval'),
      'assigned' => tr(context, 'المندوب رايح للمحل', 'Courier heading to the store'),
      'in_progress' => tr(context, 'جاري التوصيل', 'Being delivered'),
      _ => tr(context, 'من غير مندوب', 'No courier yet'),
    };

String _layerLabel(BuildContext context, _Layer layer) => switch (layer) {
      _Layer.couriers => tr(context, 'المناديب', 'Couriers'),
      _Layer.open => tr(context, 'طلبات من غير مندوب', 'Unassigned orders'),
      _Layer.cod => tr(context, 'كاش مستني موافقة', 'COD awaiting approval'),
      _Layer.inProgress => tr(context, 'طلبات مع مندوب', 'Orders with a courier'),
      _Layer.uncovered => tr(context, 'غير مغطاة', 'Uncovered'),
      _Layer.stale => tr(context, 'طلبات متأخرة', 'Stale orders'),
      _Layer.routes => tr(context, 'مسارات المناديب', 'Courier routes'),
    };

String _layerHint(BuildContext context, _Layer layer) => switch (layer) {
      _Layer.couriers => tr(context, 'أماكن المناديب بحالتهم', 'Courier positions by state'),
      _Layer.open => tr(context, 'مستنية مندوب يقبلها', 'Waiting for a courier'),
      _Layer.cod => tr(context, 'دفع عند الاستلام مستني قرارك', 'Cash on delivery awaiting your decision'),
      _Layer.inProgress => tr(context, 'المندوب رايح للمحل أو للعميل', 'Courier heading to the store or customer'),
      _Layer.uncovered => tr(context, 'مفيش مندوب متصل على بعد 5 كم', 'No online courier within 5 km'),
      _Layer.stale => tr(context, 'عدّت ساعتين من غير مندوب', 'Two hours without a courier'),
      _Layer.routes => tr(context, 'مسار كل مندوب معاه طلب (من غيرها: اللي تدوس عليه بس)', 'Every busy courier\'s trip (off: only the one you tap)'),
    };

/// The small mark of a layer in the legend and the layers sheet.
class _LayerSwatch extends StatelessWidget {
  const _LayerSwatch({required this.layer, this.size = 24});
  final _Layer layer;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (layer) {
      _Layer.couriers => (courierStateColor('free'), Icons.two_wheeler),
      _Layer.open => (_orderColor('open'), _orderIcon('open')),
      _Layer.cod => (_orderColor('cod_pending'), _orderIcon('cod_pending')),
      _Layer.inProgress => (_orderColor('in_progress'), _orderIcon('in_progress')),
      _Layer.uncovered => (AppColors.danger, Icons.priority_high),
      _Layer.stale => (_orderColor('stale'), _orderIcon('stale')),
      _Layer.routes => (AppColors.primaryDark, Icons.route),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size / 4)),
      alignment: Alignment.center,
      child: Icon(icon, color: Colors.white, size: size * 0.62),
    );
  }
}

/// An order at its pickup point: a rounded square with the category icon
/// (couriers are round pins).
class _OrderPin extends StatelessWidget {
  const _OrderPin({required this.kind, this.count = 1});
  final String kind;

  /// Orders at this point: more than one shows the number instead of the icon.
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: _orderColor(kind),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
        alignment: Alignment.center,
        child: count > 1
            ? Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))
            : Icon(_orderIcon(kind), color: Colors.white, size: 15),
      );
}

/// The store / customer end of a drawn trip.
class _EndPin extends StatelessWidget {
  const _EndPin({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: color, size: 16),
      );
}

/// Opens the layers sheet; shows how many layers are hidden.
class _LayersButton extends StatelessWidget {
  const _LayersButton({required this.hidden, required this.onTap});
  final int hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        shape: const CircleBorder(),
        elevation: 3,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Tooltip(
            message: tr(context, 'طبقات الخريطة', 'Map layers'),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Stack(alignment: Alignment.center, children: [
                Icon(Icons.layers_outlined, color: AppColors.ink),
                if (hidden > 0)
                  PositionedDirectional(
                    top: 4,
                    end: 4,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
                      child: Text('$hidden', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
}

/// Label on an uncovered area: «غير مغطاة · المنطقة».
class _UncoveredLabel extends StatelessWidget {
  const _UncoveredLabel({required this.area});
  final UncoveredArea area;

  @override
  Widget build(BuildContext context) {
    final where = area.city.trim().isNotEmpty ? area.city : '#${area.orderId}';
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.danger, width: 1.2),
        ),
        child: Text(
          tr(context, 'غير مغطاة · $where', 'Uncovered · $where'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.danger),
        ),
      ),
    );
  }
}

class _UncoveredDot extends StatelessWidget {
  const _UncoveredDot();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.danger,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
        ),
        alignment: Alignment.center,
        child: const Icon(Icons.priority_high, color: Colors.white, size: 14),
      );
}
