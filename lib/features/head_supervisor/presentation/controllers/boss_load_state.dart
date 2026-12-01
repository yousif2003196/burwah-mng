/// Generic load state for head-of-supervisors screens: loading / failure /
/// data.
sealed class BossLoadState<T> {
  const BossLoadState();
}

class BossLoading<T> extends BossLoadState<T> {
  const BossLoading();
}

class BossLoadFailure<T> extends BossLoadState<T> {
  final String message;

  const BossLoadFailure(this.message);
}

class BossLoaded<T> extends BossLoadState<T> {
  final T data;

  const BossLoaded(this.data);
}

/// Result of an action (decision / payout / summon): success plus the server
/// message as is.
class BossActionResult<T> {
  final bool success;
  final String message;
  final T? data;

  const BossActionResult.success(this.message, [this.data]) : success = true;

  const BossActionResult.failure(this.message)
      : success = false,
        data = null;
}
