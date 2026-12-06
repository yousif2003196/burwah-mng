import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';

TrafficManagerApi get tmApi => sl<TrafficManagerApi>();

/// Supervisor types as the server names them.
const tmTypes = ['merchants', 'products', 'used', 'services', 'couriers'];

String tmTypeLabel(BuildContext context, String type) => switch (type) {
      'merchants' => tr(context, 'التجار', 'Merchants'),
      'products' => tr(context, 'المنتجات', 'Products'),
      'used' => tr(context, 'المستعمل ووصلني', 'Used & Wasalny'),
      'services' => tr(context, 'الخدمات', 'Services'),
      'couriers' => tr(context, 'المناديب', 'Couriers'),
      _ => type,
    };

/// One city of the manager's governorate, from `GET cities`.
class TmCity {
  final int id;
  final String name;
  final String nameEn;
  const TmCity(this.id, this.name, this.nameEn);

  String label(BuildContext context) => isArabic(context) || nameEn.isEmpty ? name : nameEn;
}

/// The governorate's cities, loaded once per app run.
class TmCities {
  static Future<List<TmCity>>? _future;

  static Future<List<TmCity>> load() => _future ??= tmApi.cities().then((r) => r.fold(
        (_) {
          _future = null;
          return const <TmCity>[];
        },
        (data) => data
            .objs('cities')
            .map((c) => TmCity(c.integer('id'), c.str('name'), c.str('nameEn')))
            .toList(),
      ));

  static void reset() => _future = null;
}

/// "All the governorate" + one pill per city.
class TmCityFilter extends StatelessWidget {
  const TmCityFilter({super.key, required this.cityId, required this.onChanged});

  final int? cityId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TmCity>>(
      future: TmCities.load(),
      builder: (context, snap) {
        final cities = snap.data ?? const <TmCity>[];
        return OpsChips(chips: [
          OpsChipData(tr(context, 'كل المحافظة', 'Whole governorate'),
              selected: cityId == null, onTap: () => onChanged(null)),
          for (final c in cities)
            OpsChipData(c.label(context), selected: cityId == c.id, onTap: () => onChanged(c.id)),
        ]);
      },
    );
  }
}

/// Outcomes of a supervisor action as the server classifies them.
const tmOutcomes = ['approved', 'held', 'rejected', 'deleted', 'other'];

/// The outcome of a log / activity line: the server's `outcome`, or read from
/// the action key for older payloads.
String tmOutcomeOf(Json item) {
  final outcome = item.str('outcome');
  if (outcome.isNotEmpty) return outcome;
  final k = item.str('action').toLowerCase();
  if (k.contains('unsuspend') || k.contains('reactivat') || k.contains('reopen')) return 'other';
  if (k.contains('delet') || k.contains('remov')) return 'deleted';
  if (k.contains('reject')) return 'rejected';
  if (k.contains('hold') || k.contains('held') || k.contains('suspend') || k.contains('hide') || k.contains('info')) {
    return 'held';
  }
  if (k.contains('approv') || k.contains('accept')) return 'approved';
  return 'other';
}

String tmOutcomeLabel(BuildContext context, String outcome) => switch (outcome) {
      'approved' => tr(context, 'اتقبلت', 'Approved'),
      'held' => tr(context, 'اتعلّقت', 'On hold'),
      'rejected' => tr(context, 'اترفضت', 'Rejected'),
      'deleted' => tr(context, 'اتحذفت', 'Deleted'),
      'other' => tr(context, 'إجراءات تانية', 'Other'),
      _ => tr(context, 'الكل', 'All'),
    };

OpsTone tmOutcomeTone(String outcome) => switch (outcome) {
      'approved' => OpsTone.success,
      'held' => OpsTone.warning,
      'rejected' => OpsTone.danger,
      'deleted' => OpsTone.dark,
      _ => OpsTone.neutral,
    };
