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
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_map.dart';

/// Live tracking (LiveMap.png): courier positions colored by state, a
/// couriers / coverage toggle (uncovered areas in dashed red), a city filter,
/// and a bottom sheet with counters and the courier list. Positions refresh
/// every 20 seconds while the tab is open.
class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  // Not a literal: keeps the dashed pattern out of constant evaluation.
  static final List<double> _dash = [10, 6];
  int? _cityId;
  bool _coverage = false;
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
              options: MapOptions(initialCenter: centerOf(positioned.map((c) => c.position!)), initialZoom: 12),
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
                MarkerLayer(markers: [
                  for (final c in positioned)
                    Marker(
                      point: ll(c.position!),
                      width: 34,
                      height: 34,
                      child: GestureDetector(
                        onTap: () => _open(c),
                        child: CourierPin(
                          color: courierStateColor(c.online ? c.state : 'offline'),
                          cashRing: c.cashInHand > 0,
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
                labels: [tr(context, 'المناديب', 'Couriers'), tr(context, 'التغطية', 'Coverage')],
                index: _coverage ? 1 : 0,
                onChanged: (i) => setState(() => _coverage = i == 1),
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
                        onTap: () => setState(() => _coverage = true)),
                  ]),
                  const SizedBox(height: 10),
                  if (context.can(Permission.broadcast))
                    OpsButton(
                      label: tr(context, 'بث إشعار', 'Broadcast'),
                      icon: Icons.campaign_outlined,
                      kind: OpsButtonKind.tonal,
                      onPressed: () => pushPage<void>(context, CourierMessagesScreen(cityId: _cityId)),
                    ),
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
