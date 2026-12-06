/// Head-of-supervisors account data as the backend returns it
/// (`api/BossOfSupervisor/profile` and `api/BossOfSupervisor/wallet`).

/// A supervisor's account status and real indicators
/// (`supervisors/{id}/profile`).
class HeadSupervisorAccountInfo {
  const HeadSupervisorAccountInfo({
    required this.activeSessions,
    required this.adDecisions,
    required this.approved,
    required this.rejected,
    required this.otherActions,
    required this.frozen,
    required this.deletionPending,
    this.lastActivity,
    this.lastPasswordChange,
    this.createdAt,
    this.suspendedUntil,
    this.suspensionNote = '',
    this.canReviewAds = true,
    this.canHideAds = true,
    this.role = '',
    this.decisionsLast7Days = 0,
    this.decisionsLast30Days = 0,
    this.approvalRate,
    this.avgReviewMinutes,
    this.measuredDecisions = 0,
  });

  final int activeSessions;
  final int adDecisions;
  final int approved;
  final int rejected;
  final int otherActions;
  final bool frozen;
  final bool deletionPending;
  final DateTime? lastActivity;
  final DateTime? lastPasswordChange;
  final DateTime? createdAt;

  /// End of the suspension; null with [frozen] = suspended until the
  /// investigation ends.
  final DateTime? suspendedUntil;
  final String suspensionNote;
  final bool canReviewAds;
  final bool canHideAds;

  /// The account's server role (SupervisorForAd ...).
  final String role;
  final int decisionsLast7Days;
  final int decisionsLast30Days;

  /// Approval rate of ad decisions (null when there are no decisions).
  final int? approvalRate;

  /// Average ad review minutes over the last 30 days.
  final double? avgReviewMinutes;

  /// Decisions whose review time was measured (from opening the item to the
  /// decision).
  final int measuredDecisions;

  bool get handlesAds =>
      role == 'SupervisorForAd' || role == 'SupervisorUsed';
}

/// Read-only ad preview from the supervisor's log.
class HeadSupervisorAdPreview {
  const HeadSupervisorAdPreview({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.status,
    required this.sellerName,
    required this.reviewNote,
    required this.imageUrls,
    this.createdAt,
    this.reviewedAt,
  });

  final int id;
  final String title;
  final String description;
  final double price;
  final String status;
  final String sellerName;
  final String reviewNote;
  final List<String> imageUrls;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
}

/// A supervisor deletion request pending with the admin (`deletion-requests`).
class HeadSupervisorDeletionRequest {
  const HeadSupervisorDeletionRequest({
    required this.supervisorId,
    required this.supervisorName,
    required this.role,
    required this.reason,
    required this.notes,
    required this.requestedBy,
    required this.requestedAt,
    this.governorate = '',
    this.trafficManagerName = '',
    this.requestedByTrafficManager = false,
  });

  final int supervisorId;
  final String supervisorName;
  final String role;
  final String reason;
  final String notes;
  final String requestedBy;
  final DateTime requestedAt;

  /// محافظة المشرف المطلوب حذفه.
  final String governorate;

  /// مدير الحركة المسؤول عن المشرف (أو اللي طلب الحذف).
  final String trafficManagerName;

  /// الطلب جاي من مدير الحركة نفسه (مش المدير التنفيذي).
  final bool requestedByTrafficManager;
}

/// A server rejection with a user-friendly message (e.g. insufficient balance).
class HeadSupervisorApiRejection implements Exception {
  const HeadSupervisorApiRejection(this.message);
  final String message;

  @override
  String toString() => message;
}

/// One day of the departments' decision trend ("overview" dashboard).
class HeadSupervisorTrendDay {
  const HeadSupervisorTrendDay({
    required this.date,
    required this.merchant,
    required this.wasalny,
    required this.products,
    required this.services,
  });

  final DateTime date;
  final int merchant;
  final int wasalny;
  final int products;
  final int services;
}

/// Head-of-supervisors dashboard indicators from `dashboard-overview`.
class HeadSupervisorDashboard {
  const HeadSupervisorDashboard({
    required this.todayActions,
    required this.activeSupervisors,
    required this.trend,
  });

  final int todayActions;
  final int activeSupervisors;
  final List<HeadSupervisorTrendDay> trend;
}
