import 'dart:math' as math;

import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';

/// A group of couriers standing close to each other on the live map.
class CourierCluster {
  CourierCluster(this.couriers, this.center);

  final List<LiveCourier> couriers;
  final GeoPoint center;

  int get count => couriers.length;
  int get online => couriers.where((c) => c.online).length;
  int get free => couriers.where((c) => c.online && c.state == 'free').length;
  int get busy => couriers.where((c) => c.online && c.state == 'busy').length;

  /// The farthest courier from the center, in km (the spread of the group).
  double get spreadKm =>
      couriers.fold(0.0, (m, c) => math.max(m, distanceKm(center, c.position!)));
}

/// Groups couriers whose positions are within [radiusKm] of a group's seed
/// courier. Greedy (the biggest groups come out first), good enough for the
/// few hundred couriers a supervisor sees.
List<CourierCluster> clusterCouriers(List<LiveCourier> couriers, double radiusKm) {
  final all = couriers.where((c) => c.position != null).toList();
  final n = all.length;
  // Neighbour counts once (O(n²)), then seed groups from the densest couriers,
  // so busy spots stay whole.
  final near = List.generate(n, (_) => <int>[]);
  for (var i = 0; i < n; i++) {
    for (var j = i; j < n; j++) {
      if (i == j || distanceKm(all[i].position!, all[j].position!) <= radiusKm) {
        near[i].add(j);
        if (i != j) near[j].add(i);
      }
    }
  }
  final order = List.generate(n, (i) => i)..sort((a, b) => near[b].length.compareTo(near[a].length));
  final taken = List.filled(n, false);
  final groups = <CourierCluster>[];
  for (final seed in order) {
    if (taken[seed]) continue;
    final members = <LiveCourier>[];
    for (final j in near[seed]) {
      if (taken[j]) continue;
      taken[j] = true;
      members.add(all[j]);
    }
    final lat = members.map((c) => c.position!.lat).reduce((a, b) => a + b) / members.length;
    final lng = members.map((c) => c.position!.lng).reduce((a, b) => a + b) / members.length;
    groups.add(CourierCluster(members, (lat: lat, lng: lng)));
  }
  groups.sort((a, b) => b.count.compareTo(a.count));
  return groups;
}

/// Metres that one screen pixel covers at [zoom] around [lat] (web mercator).
double metersPerPixel(double lat, double zoom) =>
    156543.03392 * math.cos(lat * math.pi / 180) / math.pow(2, zoom);

double distanceKm(GeoPoint a, GeoPoint b) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLng = rad(b.lng - a.lng);
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}
