import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';

/// One governorate of a supervisor's scope: its name and the cities in it
/// (empty = every city of the governorate).
class SupervisorAreaGroup {
  const SupervisorAreaGroup(this.governorate, this.cities);

  final String governorate;
  final List<String> cities;

  bool get allCities => cities.isEmpty;
}

/// Number of governorates in Egypt: covering all of them in full = nationwide.
const int egyptGovernoratesCount = 27;

/// More governorates than this on a card = shown as «wide scope +N».
const int supervisorCardMaxGovernorates = 3;

/// Parses the server's `areasText` («كل مدن الجيزة · البحيرة: دمنهور، رشيد»)
/// into one group for each governorate, in the server's order.
List<SupervisorAreaGroup> parseSupervisorAreas(String areasText) {
  final groups = <SupervisorAreaGroup>[];
  for (final raw in areasText.split(' · ')) {
    final part = raw.trim();
    if (part.isEmpty) continue;
    if (part.startsWith('كل مدن ')) {
      groups.add(SupervisorAreaGroup(part.substring('كل مدن '.length).trim(), const []));
      continue;
    }
    final colon = part.indexOf(':');
    if (colon < 0) {
      groups.add(SupervisorAreaGroup(part, const []));
      continue;
    }
    final cities = part
        .substring(colon + 1)
        .split('،')
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    groups.add(SupervisorAreaGroup(part.substring(0, colon).trim(), cities));
  }
  return groups;
}

bool _isNationwide(List<SupervisorAreaGroup> groups) =>
    groups.length >= egyptGovernoratesCount && groups.every((g) => g.allCities);

/// The supervisor's scope on a card: every governorate by name («البحيرة · القاهرة»).
/// Over [supervisorCardMaxGovernorates]: the first two and a «wide scope +N» badge;
/// every governorate in full: «nationwide». [fallback] shows when [areasText] is empty.
class SupervisorAreasSummary extends StatelessWidget {
  const SupervisorAreasSummary(this.areasText, {super.key, this.fallback = '', this.style, this.dark = false});

  final String areasText;
  final String fallback;
  final TextStyle? style;

  /// On a dark card (light text and badge).
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    final text = style ?? TextStyle(fontSize: 12, color: AppColors.textSecondary);
    final groups = parseSupervisorAreas(areasText);
    if (groups.isEmpty) {
      return fallback.isEmpty ? const SizedBox.shrink() : Text(fallback, style: text);
    }
    if (_isNationwide(groups)) return _ScopeBadge(ar ? 'كل الجمهورية' : 'Nationwide', dark: dark);
    final names = groups.map((g) => g.governorate).toList();
    if (names.length <= supervisorCardMaxGovernorates) return Text(names.join(' · '), style: text);
    final more = names.length - 2;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(names.take(2).join(' · '), style: text),
        _ScopeBadge(ar ? 'نطاق واسع +$more' : 'Wide scope +$more', dark: dark),
      ],
    );
  }
}

class _ScopeBadge extends StatelessWidget {
  const _ScopeBadge(this.label, {required this.dark});

  final String label;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.14) : AppColors.infoLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: dark ? Colors.white24 : AppColors.infoBorder),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.public_rounded, size: 13, color: dark ? Colors.white : AppColors.infoDark),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: dark ? Colors.white : AppColors.infoDark)),
      ]),
    );
  }
}

/// The supervisor's whole scope, laid out: one row for each governorate with its
/// cities as chips (or «all cities»). Shown on the supervisor's page from the
/// executive, the traffic manager and the admin. [fallback] shows when [areasText] is empty.
class SupervisorAreasDetails extends StatelessWidget {
  const SupervisorAreasDetails(this.areasText,
      {super.key, this.fallback = '', this.margin = const EdgeInsets.only(bottom: 12)});

  final String areasText;
  final String fallback;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    final groups = parseSupervisorAreas(areasText);
    final nationwide = _isNationwide(groups);
    final wide = groups.length > supervisorCardMaxGovernorates;
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.map_outlined, size: 18, color: AppColors.primaryDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(ar ? 'النطاق' : 'Scope',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink)),
          ),
          if (groups.isNotEmpty)
            Text(
              nationwide
                  ? (ar ? 'كل الجمهورية' : 'Nationwide')
                  : ar
                      ? '${groups.length} ${groups.length == 1 ? 'محافظة' : 'محافظات'}${wide ? ' · نطاق واسع' : ''}'
                      : '${groups.length} governorate${groups.length == 1 ? '' : 's'}${wide ? ' · wide scope' : ''}',
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: wide || nationwide ? AppColors.infoDark : AppColors.textSecondary),
            ),
        ]),
        const SizedBox(height: 10),
        if (groups.isEmpty)
          Text(fallback.isEmpty ? (ar ? 'النطاق مش متحدد' : 'No scope set') : fallback,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary))
        else if (nationwide)
          Text(ar ? 'كل مدن كل المحافظات' : 'Every city in every governorate',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.ink))
        else
          for (var i = 0; i < groups.length; i++) ...[
            if (i > 0) Divider(height: 18, color: AppColors.borderLight),
            _GovernorateRow(groups[i], ar: ar),
          ],
      ]),
    );
  }
}

class _GovernorateRow extends StatelessWidget {
  const _GovernorateRow(this.group, {required this.ar});

  final SupervisorAreaGroup group;
  final bool ar;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.location_on_outlined, size: 16, color: AppColors.infoDark),
        const SizedBox(width: 6),
        Expanded(
          child: Text(group.governorate,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.ink)),
        ),
        Text(
          group.allCities
              ? (ar ? 'كل المدن' : 'All cities')
              : ar
                  ? '${group.cities.length} ${group.cities.length == 1 ? 'مدينة' : 'مدن'}'
                  : '${group.cities.length} cit${group.cities.length == 1 ? 'y' : 'ies'}',
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      ]),
      if (!group.allCities) ...[
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final city in group.cities)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.infoBorder),
              ),
              child: Text(city, style: TextStyle(fontSize: 12, color: AppColors.ink)),
            ),
        ]),
      ],
    ]);
  }
}

/// The card summary as one line of text, for list rows that take a plain subtitle:
/// «البحيرة · القاهرة», «البحيرة · القاهرة · نطاق واسع +3» or «كل الجمهورية».
/// Empty when [areasText] is empty.
String supervisorAreasShort(String areasText, {bool arabic = true}) {
  final groups = parseSupervisorAreas(areasText);
  if (groups.isEmpty) return '';
  if (_isNationwide(groups)) return arabic ? 'كل الجمهورية' : 'Nationwide';
  final names = groups.map((g) => g.governorate).toList();
  if (names.length <= supervisorCardMaxGovernorates) return names.join(' · ');
  final more = names.length - 2;
  return '${names.take(2).join(' · ')} · ${arabic ? 'نطاق واسع +$more' : 'wide scope +$more'}';
}
