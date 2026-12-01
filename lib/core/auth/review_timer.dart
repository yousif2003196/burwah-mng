import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';

/// Tells the server the supervisor opened an item (for screens that don't fetch
/// its details from the server), which starts the review timer until the
/// decision. Runs in the background without blocking the screen.
class ReviewTimer {
  ReviewTimer._();

  static const _roles = {
    'SupervisorForAd',
    'SupervisorForMerchant',
    'SupervisorForServices',
    'SupervisorUsed',
    'Accountant',
  };

  /// [type]: ad / ticket / service / provider / merchant / order / wasalny / topup / withdrawal.
  /// [reference]: the id or a reference containing it (SRV-12, AD-5, srv-wd-7,
  /// #TCK-3).
  static void open(String type, Object? reference) {
    if (!AuthSession.isSignedIn || !_roles.contains(AuthSession.backendRole)) return;
    final match = RegExp(r'(\d+)').allMatches('${reference ?? ''}').lastOrNull;
    final id = match == null ? null : int.tryParse(match.group(1)!);
    if (id == null || id <= 0) return;
    sl<ApiConsumer>(instanceName: 'berwah')
        .post<Object>('api/ReviewTimer/open', data: {'type': type, 'id': id})
        .then((_) {}, onError: (_) {});
  }
}
