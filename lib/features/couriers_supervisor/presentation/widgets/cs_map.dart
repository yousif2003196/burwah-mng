import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';

/// Map helpers shared by the live map, the courier profile and the zone
/// editor (flutter_map + OpenStreetMap tiles).
LatLng ll(GeoPoint p) => LatLng(p.lat, p.lng);
GeoPoint gp(LatLng p) => (lat: p.latitude, lng: p.longitude);

/// Fallback center when nothing has a position yet (Cairo).
const LatLng kDefaultCenter = LatLng(30.0444, 31.2357);

Widget osmTiles() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.barwah.admin',
    );

/// Center of a set of points (average), or [kDefaultCenter].
LatLng centerOf(Iterable<GeoPoint> points) {
  final list = points.toList();
  if (list.isEmpty) return kDefaultCenter;
  final lat = list.map((p) => p.lat).reduce((a, b) => a + b) / list.length;
  final lng = list.map((p) => p.lng).reduce((a, b) => a + b) / list.length;
  return LatLng(lat, lng);
}

/// A round courier pin: state color fill, amber ring when holding cash.
class CourierPin extends StatelessWidget {
  const CourierPin({super.key, required this.color, this.cashRing = false, this.label});
  final Color color;
  final bool cashRing;
  final String? label;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: cashRing ? const Color(0xFFF59E0B) : Colors.white, width: cashRing ? 3.5 : 2.5),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
        ),
        alignment: Alignment.center,
        child: label == null
            ? const Icon(Icons.two_wheeler, color: Colors.white, size: 16)
            : Text(label!, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
      );
}
