import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/ops_api.dart';

typedef UrJson = Map<String, dynamic>;
typedef UrResult<T> = Future<Either<Failure, T>>;

/// «إعلانات بدون مشرف», `api/UnassignedReviews/*`: items needing review in an
/// area with no supervisor of their section. The traffic manager sees his
/// governorate, the executive manager every governorate.
///
/// Kinds: products | used | services | wasalny.
class UnassignedReviewsApi {
  UnassignedReviewsApi(this._api);

  final OpsApi _api;
  static const _base = 'api/UnassignedReviews';

  /// status: active (open + assigned) | open | assigned | all.
  /// `{counts: {open, assigned}, items: [...]}`.
  UrResult<UrJson> list({String status = 'active', String? kind, int? governorateId}) =>
      OpsApi.guard(() async => asJson(await _api.get(_base, query: {
            'status': status,
            'kind': kind,
            'governorateId': governorateId,
          })));

  /// Supervisors of the same section in the same governorate.
  UrResult<List<UrJson>> candidates(int id) =>
      OpsApi.guard(() async => asJsonList(await _api.get('$_base/$id/candidates')));

  UrResult<OpsResult> assign(int id, {required int supervisorId, String? note}) =>
      OpsApi.guard(() => _api.post('$_base/$id/assign', {'supervisorId': supervisorId, 'note': note}));

  /// action: accept | reject | hold. Allowed only when the governorate has no
  /// supervisor of the item's section (`canDecide` on the item).
  UrResult<OpsResult> decide(int id, {required String action, String? note}) =>
      OpsApi.guard(() => _api.post('$_base/$id/decide', {'action': action, 'note': note}));
}
