import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';

TrafficManagerApi get tmApi => sl<TrafficManagerApi>();

/// Supervisor types as the server names them.
/// (المنتجات الجديدة والمستعمل بقوا «مشرف المنتجات» واحد؛ ووصلني مشرف لوحده.)
const tmTypes = ['merchants', 'products', 'services', 'wasalny', 'couriers'];

String tmTypeLabel(BuildContext context, String type) => switch (type) {
      'merchants' => tr(context, 'التجار', 'Merchants'),
      'products' || 'used' => tr(context, 'المنتجات', 'Products'),
      'wasalny' => tr(context, 'وصلني', 'Wasalny'),
      'services' => tr(context, 'الخدمات', 'Services'),
      'couriers' => tr(context, 'المناديب', 'Couriers'),
      _ => type,
    };

/// One place of the manager's supervisors, from `GET cities` → `areas`.
/// [id] is a [TmPlace] key (governorate + city), because the traffic manager
/// is not tied to one governorate and city ids repeat between governorates.
class TmCity {
  final int id;
  final int governorateId;
  final String name;
  final String nameEn;
  final String governorate;
  final String governorateEn;
  const TmCity(this.id, this.governorateId, this.name, this.nameEn, this.governorate, this.governorateEn);

  String label(BuildContext context) => isArabic(context) || nameEn.isEmpty ? name : nameEn;
  String governorateLabel(BuildContext context) =>
      isArabic(context) || governorateEn.isEmpty ? governorate : governorateEn;
}

/// One governorate where the manager has supervisors, with their cities.
class TmArea {
  final int governorateId;
  final String name;
  final String nameEn;
  final List<TmCity> cities;
  const TmArea(this.governorateId, this.name, this.nameEn, this.cities);

  int get key => TmPlace.key(governorateId);
  String label(BuildContext context) => isArabic(context) || nameEn.isEmpty ? name : nameEn;
}

/// The governorates and cities of the manager's supervisors, loaded once per
/// app run ([reset] after adding a supervisor or changing a scope).
class TmCities {
  static Future<List<TmArea>>? _future;

  static Future<List<TmArea>> areas() => _future ??= tmApi.cities().then((r) => r.fold(
        (_) {
          _future = null;
          return const <TmArea>[];
        },
        (data) => [
          for (final a in data.objs('areas'))
            TmArea(
              a.integer('governorateId'),
              a.str('governorate'),
              a.str('governorateEn'),
              [
                for (final c in a.objs('cities'))
                  TmCity(TmPlace.key(a.integer('governorateId'), c.integer('id')), a.integer('governorateId'),
                      c.str('name'), c.str('nameEn'), a.str('governorate'), a.str('governorateEn')),
              ],
            ),
        ],
      ));

  /// Every city of every area (for pickers that need a city).
  static Future<List<TmCity>> load() => areas().then((list) => [for (final a in list) ...a.cities]);

  static void reset() => _future = null;
}

/// "All my supervisors' places" + a pill per governorate (when there is more
/// than one) + a pill per city. Values are [TmPlace] keys.
class TmCityFilter extends StatelessWidget {
  const TmCityFilter({super.key, required this.cityId, required this.onChanged});

  final int? cityId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TmArea>>(
      future: TmCities.areas(),
      builder: (context, snap) {
        final areas = snap.data ?? const <TmArea>[];
        final many = areas.length > 1;
        return OpsChips(chips: [
          OpsChipData(tr(context, 'كل المناطق', 'All areas'), selected: cityId == null, onTap: () => onChanged(null)),
          for (final a in areas) ...[
            if (many) OpsChipData(a.label(context), selected: cityId == a.key, onTap: () => onChanged(a.key)),
            for (final c in a.cities)
              OpsChipData(many ? '${c.label(context)} · ${a.label(context)}' : c.label(context),
                  selected: cityId == c.id, onTap: () => onChanged(c.id)),
          ],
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
