import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_map.dart';

/// Courier zone (Zone.png): specific areas (polygon: tap the map to add a
/// point, tap a point to remove it, plus ready-made areas from the
/// supervisor's cities) or a circle around a point. Pops true when saved.
class CourierZoneScreen extends StatefulWidget {
  const CourierZoneScreen({super.key, required this.courierId, required this.name, this.current, this.position});
  final int courierId;
  final String name;
  final CourierZone? current;
  final GeoPoint? position;

  @override
  State<CourierZoneScreen> createState() => _CourierZoneScreenState();
}

class _CourierZoneScreenState extends State<CourierZoneScreen> {
  late bool _circle = widget.current?.isCircle ?? false;
  late final List<LatLng> _points = [...?widget.current?.points.map(ll)];
  late LatLng? _center = widget.current?.center != null ? ll(widget.current!.center!) : (widget.position != null ? ll(widget.position!) : null);
  late double _radiusKm = widget.current?.radiusKm ?? 3;
  late final Set<String> _areas = {...?widget.current?.areas};
  bool _busy = false;

  double get _areaKm2 => _circle ? math.pi * _radiusKm * _radiusKm : _polygonArea(_points);

  /// Shoelace on an equirectangular projection; good enough for an estimate.
  static double _polygonArea(List<LatLng> pts) {
    if (pts.length < 3) return 0;
    final lat0 = pts.map((p) => p.latitude).reduce((a, b) => a + b) / pts.length;
    final kx = 111.320 * math.cos(lat0 * math.pi / 180);
    const ky = 110.574;
    var sum = 0.0;
    for (var i = 0; i < pts.length; i++) {
      final a = pts[i], b = pts[(i + 1) % pts.length];
      sum += (a.longitude * kx) * (b.latitude * ky) - (b.longitude * kx) * (a.latitude * ky);
    }
    return sum.abs() / 2;
  }

  bool get _valid => _circle ? _center != null && _radiusKm > 0 : (_points.length >= 3 || _areas.isNotEmpty);

  Future<void> _save() async {
    setState(() => _busy = true);
    final zone = CourierZone(
      type: _circle ? 'circle' : 'polygon',
      points: _points.map(gp).toList(),
      center: _center == null ? null : gp(_center!),
      radiusKm: _radiusKm,
      areas: _areas.toList(),
    );
    final ok = await perform(context, csRepo.saveZone(widget.courierId, zone));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  Future<void> _clear() async {
    if (await perform(context, csRepo.clearZone(widget.courierId)) && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final cities = SupervisorScope.current.value?.cities ?? const <ScopeCity>[];
    final start = _center ?? (_points.isNotEmpty ? _points.first : kDefaultCenter);
    return OpsPage(
      title: tr(context, 'تحديد النطاق', 'Work zone'),
      subtitle: widget.name,
      actions: [
        if (widget.current != null) TextButton(onPressed: _clear, child: Text(tr(context, 'إلغاء النطاق', 'Remove zone'))),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          OpsSegmented(
            labels: [tr(context, 'مناطق محددة', 'Specific areas'), tr(context, 'دايرة حوالين نقطة', 'Circle around a point')],
            index: _circle ? 1 : 0,
            onChanged: (i) => setState(() => _circle = i == 1),
          ),
          const SizedBox(height: 10),
          Text(
            _circle
                ? tr(context, 'اضغط على الخريطة عشان تحدد المركز', 'Tap the map to set the center')
                : tr(context, 'اضغط على الخريطة تضيف نقطة، واضغط على النقطة تشيلها', 'Tap the map to add a point; tap a point to remove it'),
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 320,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: start,
                  initialZoom: 12.5,
                  onTap: (_, p) => setState(() {
                    if (_circle) {
                      _center = p;
                    } else {
                      _points.add(p);
                    }
                  }),
                ),
                children: [
                  osmTiles(),
                  if (_circle && _center != null)
                    CircleLayer(circles: [
                      CircleMarker(
                        point: _center!,
                        radius: _radiusKm * 1000,
                        useRadiusInMeter: true,
                        color: AppColors.primaryDark.withValues(alpha: 0.15),
                        borderColor: AppColors.primaryDark,
                        borderStrokeWidth: 2,
                      ),
                    ]),
                  if (!_circle && _points.length >= 2)
                    PolygonLayer(polygons: [
                      Polygon(points: _points, color: AppColors.primaryDark.withValues(alpha: 0.15), borderColor: AppColors.primaryDark, borderStrokeWidth: 2),
                    ]),
                  MarkerLayer(markers: [
                    if (_circle && _center != null)
                      Marker(point: _center!, width: 26, height: 26, child: Icon(Icons.my_location, color: AppColors.primaryDark)),
                    if (!_circle)
                      for (var i = 0; i < _points.length; i++)
                        Marker(
                          point: _points[i],
                          width: 24,
                          height: 24,
                          child: GestureDetector(
                            onTap: () => setState(() => _points.removeAt(i)),
                            child: CourierPin(color: AppColors.primaryDark, label: '${i + 1}'),
                          ),
                        ),
                  ]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_circle) ...[
            OpsLabel(tr(context, 'نصف القطر', 'Radius'), trailing: Text(tr(context, '${_radiusKm.toStringAsFixed(1)} كم', '${_radiusKm.toStringAsFixed(1)} km'))),
            Slider(value: _radiusKm, min: 0.5, max: 20, divisions: 39, onChanged: (v) => setState(() => _radiusKm = v)),
          ] else ...[
            if (_points.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    _points.removeLast();
                  }),
                  icon: const Icon(Icons.undo, size: 18),
                  label: Text(tr(context, 'تراجع عن آخر نقطة', 'Undo last point')),
                ),
              ),
            if (cities.isNotEmpty) ...[
              OpsLabel(tr(context, 'مناطق جاهزة', 'Ready-made areas')),
              OpsChoiceWrap(
                options: [for (final c in cities) isArabic(context) ? c.name : c.nameEn],
                isSelected: _areas.contains,
                onTap: (a) => setState(() => _areas.contains(a) ? _areas.remove(a) : _areas.add(a)),
              ),
            ],
          ],
          OpsCard(
            child: Row(children: [
              Expanded(child: Text(tr(context, 'المساحة التقريبية', 'Approximate area'), style: TextStyle(color: AppColors.textSecondary))),
              Text(tr(context, '${_areaKm2.toStringAsFixed(1)} كم²', '${_areaKm2.toStringAsFixed(1)} km²'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            ]),
          ),
          OpsNote(tr(context,
              'المندوب مش هيشوف طلبات برا النطاق إلا لو أنت أسندتها له. هيوصله إشعار بالنطاق الجديد، والرحلة الشغالة مش هتتأثر.',
              'The courier will not see orders outside the zone unless you assign them. They get notified; the current trip is not affected.')),
          OpsButton(label: tr(context, 'حفظ النطاق', 'Save zone'), busy: _busy, onPressed: _valid && !_busy ? _save : null),
        ],
      ),
    );
  }
}
