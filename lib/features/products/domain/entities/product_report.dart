/// Ads supervisor performance report for a period (today / week / month / all /
/// custom).
class ProductReport {
  const ProductReport({
    required this.reviewed,
    required this.approved,
    required this.declined,
    required this.suspended,
    required this.pending,
    required this.approvalRate,
    required this.rejectionRate,
    required this.logs,
    this.averageMinutes,
    this.myAverageMinutes,
    this.myMeasuredDecisions = 0,
    this.myDecided = 0,
    this.myApproved = 0,
    this.myRejected = 0,
    this.mySuspended = 0,
    this.myApprovalRate = 0,
    this.previousReviewed = 0,
    this.changePercent,
    this.categories = const [],
    this.promotions = const ProductReportPromotions(),
  });

  final int reviewed;
  final int approved;
  final int declined;
  final int suspended;
  final int pending;
  final double approvalRate;
  final double rejectionRate;

  /// Average review time in minutes (null when there are no decisions in the
  /// period).
  final double? averageMinutes;

  /// The supervisor's own average review time (from opening the ad to the
  /// decision) and the number of measured decisions.
  final double? myAverageMinutes;
  final int myMeasuredDecisions;

  /// قرارات المشرف نفسه في الفترة (آخر قرار له على كل إعلان).
  final int myDecided;
  final int myApproved;
  final int myRejected;
  final int mySuspended;
  final double myApprovalRate;
  final int previousReviewed;

  /// Change from the previous period in percent (null when there's no previous
  /// period to compare).
  final double? changePercent;
  final List<ProductReportCategory> categories;
  final ProductReportPromotions promotions;
  final List<ProductReportLog> logs;
}

/// Ads distribution for one category.
class ProductReportCategory {
  const ProductReportCategory({
    required this.id,
    required this.name,
    required this.count,
    required this.approved,
    required this.rejected,
    required this.suspended,
    required this.pending,
    required this.percent,
  });

  final int id;
  final String name;
  final int count;
  final int approved;
  final int rejected;
  final int suspended;
  final int pending;
  final double percent;
}

/// Promotion figures (featured / VIP) for the period.
class ProductReportPromotions {
  const ProductReportPromotions({
    this.featuredRequests = 0,
    this.vipRequests = 0,
    this.revenue = 0,
    this.pendingRequests = 0,
    this.runningFeatured = 0,
    this.runningVip = 0,
    this.waitingVip = 0,
    this.vipLimit = 0,
  });

  final int featuredRequests;
  final int vipRequests;
  final double revenue;
  final int pendingRequests;
  final int runningFeatured;
  final int runningVip;
  final int waitingVip;
  final int vipLimit;
}

/// A recent decision in the report log.
class ProductReportLog {
  const ProductReportLog({
    required this.adNumber,
    required this.title,
    required this.actionType,
    required this.reason,
    required this.timeAgo,
    this.supervisorName = '',
    this.at,
  });

  final String adNumber;
  final String title;
  final String actionType;
  final String reason;
  final String timeAgo;
  final String supervisorName;
  final DateTime? at;
}
