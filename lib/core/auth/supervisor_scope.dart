import 'package:flutter/widgets.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';

/// What a supervisor may do. The traffic manager turns these on and off per
/// supervisor (TM_AddSup); the server enforces them too, the app only hides
/// the buttons (HANDOFF 3.4).
enum Permission {
  accept('accept'),
  hold('hold'),
  reject('reject'),
  suspend('suspend'),
  escalate('escalate'),
  broadcast('broadcast'),
  assignOrders('assign'),
  cancelTrips('cancel_trip'),
  editZones('zones'),
  manageCash('cash'),
  withdraw('withdraw');

  const Permission(this.key);
  final String key;
}

/// Cities (or a whole governorate) outside the supervisor's own governorate
/// that he also covers.
class ScopeExtraArea {
  final String governorate;
  final String governorateEn;
  final bool allCities;
  final List<ScopeCity> cities;
  const ScopeExtraArea(this.governorate, this.governorateEn, this.allCities, this.cities);
}

/// A city in the supervisor's area.
class ScopeCity {
  final int id;
  final String name;
  final String nameEn;
  const ScopeCity(this.id, this.name, this.nameEn);
}

/// The signed-in supervisor's area: governorate, cities, the traffic manager
/// they follow, and their permissions. Filtering happens on the server; the
/// app only shows it ("follows: traffic manager · governorate").
class SupervisorScope {
  final int? governorateId;
  final String governorate;
  final String governorateEn;
  final List<ScopeCity> cities;
  final bool allCities;
  final int? managerId;
  final String managerName;

  /// `trafficManager` or `headOfSupervisors`.
  final String managerRole;
  final Set<String> permissions;

  /// Areas outside his own governorate (empty = his governorate only).
  final List<ScopeExtraArea> extraAreas;

  /// false = the supervisor has no permission list yet (older accounts): every
  /// action is allowed, as before.
  final bool permissionsConfigured;

  /// false = his traffic manager (or the executive) hasn't set his cities yet.
  final bool isDistributed;

  /// A general supervisor (under the general traffic manager): no governorate
  /// or cities by design. He receives whatever has no supervisor in its area
  /// (merchants who registered without a supervisor code, ads, products,
  /// requests and couriers in areas without a supervisor).
  final bool isGeneral;

  /// Server text for his areas ("all areas without a supervisor" for a general one).
  final String areasText;

  /// No work area yet (no governorate, or not distributed): the server shows
  /// him nothing until it's set (ScopePendingNotice tells him so). Never true
  /// for a general supervisor, who has no area on purpose.
  bool get pendingArea => !isGeneral && (governorateId == null || !isDistributed);

  const SupervisorScope({
    this.governorateId,
    this.governorate = '',
    this.governorateEn = '',
    this.cities = const [],
    this.allCities = true,
    this.managerId,
    this.managerName = '',
    this.managerRole = '',
    this.permissions = const {},
    this.extraAreas = const [],
    this.permissionsConfigured = false,
    this.isDistributed = true,
    this.isGeneral = false,
    this.areasText = '',
  });

  factory SupervisorScope.fromJson(Map<String, dynamic> json) => SupervisorScope(
        governorateId: json.intOrNull('governorateId'),
        governorate: json.str('governorate'),
        governorateEn: json.str('governorateEn'),
        cities: json
            .objs('cities')
            .map((c) => ScopeCity(c.integer('id'), c.str('name'), c.str('nameEn', c.str('name'))))
            .toList(),
        allCities: json.flag('allCities', true),
        managerId: json.intOrNull('managerId'),
        managerName: json.str('managerName'),
        managerRole: json.str('managerRole'),
        permissions: json.strs('permissions').toSet(),
        extraAreas: json
            .objs('extraAreas')
            .map((a) => ScopeExtraArea(
                  a.str('governorate'),
                  a.str('governorateEn', a.str('governorate')),
                  a.flag('allCities'),
                  a.objs('cities').map((c) => ScopeCity(c.integer('id'), c.str('name'), c.str('nameEn', c.str('name')))).toList(),
                ))
            .toList(),
        permissionsConfigured: json.flag('permissionsConfigured'),
        isDistributed: json.flag('isDistributed', true),
        isGeneral: json.flag('isGeneral'),
        areasText: json.str('areasText'),
      );

  bool allows(Permission permission) =>
      !permissionsConfigured || permissions.contains(permission.key);

  /// The current supervisor's scope (null until loaded or for accounts with
  /// no scope, such as admin).
  static final ValueNotifier<SupervisorScope?> current = ValueNotifier(null);

  static Future<void>? _loading;

  /// Loads the scope once per session; safe to call from every shell.
  static Future<void> ensureLoaded({bool force = false}) {
    if (!AuthSession.isSignedIn) return Future.value();
    if (!force && current.value != null) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  static Future<void> _load() async {
    final result = await OpsApi.guard(() => OpsApi(sl<ApiConsumer>(instanceName: 'berwah'))
        .get('api/SupervisorScope/me'));
    result.fold((_) {}, (data) => current.value = SupervisorScope.fromJson(asJson(data)));
  }

  static void clear() => current.value = null;

  /// true when the supervisor's escalations go to a traffic manager (the new
  /// structure); false = straight to the executive manager, as before.
  static bool get escalatesToManager {
    final scope = current.value;
    return scope != null &&
        scope.managerId != null &&
        scope.managerRole != 'headOfSupervisors';
  }

  /// Who an escalation goes to, for button and message texts.
  static String get targetAr => escalatesToManager ? 'مدير الحركة' : 'المدير التنفيذي';
  static String get targetEn => escalatesToManager ? 'traffic manager' : 'head supervisor';

  /// خط سير التصعيد من عند المشرف، لملاحظات الشاشات.
  static String get pathAr => current.value == null || escalatesToManager
      ? 'مسار التصعيد: أنت ← مدير الحركة ← المدير التنفيذي ← الأدمن'
      : 'مسار التصعيد: أنت ← المدير التنفيذي ← الأدمن (مفيش مدير حركة ليك دلوقتي)';

  /// "Follows: traffic manager · governorate" line for profiles.
  String followsLine(bool arabic) {
    final role = switch (managerRole) {
      'headOfSupervisors' => arabic ? 'المدير التنفيذي' : 'Executive manager',
      _ => arabic ? 'مدير الحركة' : 'Traffic manager',
    };
    final who = managerName.isEmpty ? role : '$role $managerName';
    if (isGeneral) {
      return '$who · ${arabic ? 'كل المناطق اللي مفيهاش مشرف' : 'All areas without a supervisor'}';
    }
    final gov = arabic ? governorate : (governorateEn.isEmpty ? governorate : governorateEn);
    return gov.isEmpty ? who : '$who · $gov';
  }
}

extension PermissionContext on BuildContext {
  /// Hide (don't just disable) buttons the supervisor has no permission for.
  bool can(Permission permission) =>
      SupervisorScope.current.value?.allows(permission) ?? true;
}
