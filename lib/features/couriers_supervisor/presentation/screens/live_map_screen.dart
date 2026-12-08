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
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_messages_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/courier_profile_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_clusters.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_map.dart';

/// Live tracking (LiveMap.png): courier positions colored by state, a
/// couriers / hotspots / coverage toggle (uncovered areas in dashed red), a
/// city filter, and a bottom sheet with counters and the courier list.
/// Couriers close together on screen are grouped into one bubble with their
/// count (tap to zoom in); the hotspots view shows where online couriers are
/// concentrated. Positions refresh every 15 seconds while the tab is open.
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
  final _map = MapController();
  bool _centered = false;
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

  void _focus(GeoPoint p, double zoom) {
    try {
      _map.move(ll(p), zoom);
    } catch (_) {}
  }

  /// A tapped bubble: zoom in on it, or list its couriers when already close.
  void _openGroup(CourierCluster g) {
    if (g.count == 1) {
      _open(g.couriers.first);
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
            ? clusterCouriers(positioned.where((c) => c.online && c.state != 'suspended').toList(), _hotspotKm)
            : const <CourierCluster>[];
        final maxHot = hotspots.isEmpty ? 1 : hotspots.first.count;
        if (!_centered && positioned.isNotEmpty) {
          _centered = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            try {
              _map.move(centerOf(positioned.map((c) => c.position!)), 13);
            } catch (_) {}
          });
        }
        return Stack(children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: centerOf(positioned.map((c) => c.position!)),
                initialZoom: 12,
                onPositionChanged: _onCamera,
              ),
              children: [
                osmTiles(),
                if (_coverage) ...[
                  CircleLayer(circles: [
                    for (final c in positioned)
                      CircleMarker(
                        point: ll(c.position!),
                        radius: 1500,
                        useRadiusInMeter: true,
                        color: courierStateColor(c.state).withValues(alpha: 0.12),
                      ),
                  ]),
                  PolygonLayer(polygons: [
                    for (final u in data.uncovered)
                      Polygon(
                        points: _circlePoints(u.center, u.radiusKm),
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderColor: AppColors.danger,
                        borderStrokeWidth: 2,
                        pattern: StrokePattern.dashed(segments: const [10, 6]),
                      ),
                  ]),
                ],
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
                ] else
                  MarkerLayer(markers: [
                    for (final g in _markerGroups(positioned))
                      g.count == 1
                          ? Marker(
                              point: ll(g.couriers.first.position!),
                              width: 34,
                              height: 34,
                              child: GestureDetector(
                                onTap: () => _open(g.couriers.first),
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
                onChanged: (i) => setState(() => _view = i),
              ),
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
                        onTap: () => setState(() => _view = 2)),
                  ]),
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
