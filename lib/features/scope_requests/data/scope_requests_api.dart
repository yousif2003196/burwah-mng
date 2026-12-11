import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/ops_api.dart';

typedef ScopeJson = Map<String, dynamic>;

/// Supervisors asking to cover more cities, and their manager deciding
/// (`api/ScopeRequests`). The request goes to the supervisor's traffic manager,
/// or the executive manager when he has none. Cities that already have a
/// supervisor of the same type are not offered to the supervisor; the manager
/// can still put more than one there on purpose ([SharedCityFailure]).
class ScopeRequestsApi {
  ScopeRequestsApi() : _api = OpsApi(sl<ApiConsumer>(instanceName: 'berwah'));

  final OpsApi _api;
  static const _base = 'api/ScopeRequests';

  /// {governorateId, primaryGovernorateId, isDistributed,
  ///  governorates[{id,ar,en,isPrimary,inScope}],
  ///  cities[{key,id,name,nameEn,status: available|mine|pending}], hiddenCount}
  /// Cities are those of [governorateId]; covered ones are left out.
  Future<Either<Failure, ScopeJson>> options({int? governorateId}) =>
      OpsApi.guard(() async => asJson(await _api.get('$_base/options', query: {'governorateId': governorateId})));

  /// My requests, newest first.
  Future<Either<Failure, List<ScopeJson>>> mine() =>
      OpsApi.guard(() async => asJsonList(await _api.get('$_base/mine')));

  /// [cityKeys] are `AreaKey.of(governorate, city)`.
  Future<Either<Failure, OpsResult>> create(List<int> cityKeys, String reason) =>
      OpsApi.guard(() => _api.post(_base, {'cityKeys': cityKeys, 'reason': reason}));

  Future<Either<Failure, OpsResult>> cancel(int id) => OpsApi.guard(() => _api.post('$_base/$id/cancel'));

  /// Requests waiting for me ([pending]) or already decided. Each:
  /// {id,status,reason,decisionNote,createdAt,decidedAt,decidedBy,type,typeAr,
  ///  supervisor{id,name,image,phone,areasText},
  ///  cities[{key,governorate,name,nameEn,approved,alreadyCovered,coveredBy[{id,name}]}]}
  Future<Either<Failure, List<ScopeJson>>> inbox({bool pending = true}) => OpsApi.guard(
      () async => asJsonList(await _api.get('$_base/inbox', query: {'status': pending ? 'pending' : 'done'})));

  /// Approve [approveKeys] (empty = reject, [note] then required). Cities in
  /// [sharedKeys] may keep their current supervisor too.
  Future<Either<Failure, OpsResult>> decide(int id,
          {required List<int> approveKeys, List<int> sharedKeys = const [], String? note}) =>
      OpsApi.guard(() => _api.post('$_base/inbox/$id/decide', {
            'approveKeys': approveKeys,
            'sharedKeys': sharedKeys,
            'note': note,
          }));
}
