/// Unified category of a status the backend sends in Arabic or English.
enum BossStatusKind {
  open,
  pending,
  underReview,
  escalated,
  rejected,
  approved,
  resolved,
  closed,
  succeeded,
  failed,
  unknown,
}

/// A server status: the original text as received plus a category that is safe
/// to use in the UI.
/// Values mix English (`Rejected`) and Arabic text (such as "escalated to the
/// head of supervisors" or "successful"), and any unknown value becomes
/// [BossStatusKind.unknown] without breaking the screen.
class BossStatus {
  final String raw;
  final BossStatusKind kind;

  const BossStatus({required this.raw, required this.kind});

  const BossStatus.unknown() : raw = '', kind = BossStatusKind.unknown;

  bool get isUrgent =>
      kind == BossStatusKind.rejected ||
      kind == BossStatusKind.escalated ||
      kind == BossStatusKind.failed;

  /// Statuses meaning the case is finished and no longer awaits a decision.
  bool get isFinal =>
      kind == BossStatusKind.approved ||
      kind == BossStatusKind.resolved ||
      kind == BossStatusKind.closed;
}
