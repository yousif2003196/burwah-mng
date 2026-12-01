/// تقرير أداء مشرف الإعلانات لفترة (اليوم / الأسبوع / الشهر / الكل / مخصص).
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

  /// متوسط وقت المراجعة بالدقائق (null لو مفيش قرارات في الفترة).
  final double? averageMinutes;

  /// متوسط وقت مراجعة المشرف نفسه (من فتحه للإعلان لحد قراره) وعدد القرارات اللي اتقاست.
  final double? myAverageMinutes;
  final int myMeasuredDecisions;

  /// قرارات المشرف نفسه في الفترة (آخر قرار له على كل إعلان).
  final int myDecided;
  final int myApproved;
  final int myRejected;
  final int mySuspended;
  final double myApprovalRate;
  final int previousReviewed;

  /// نسبة التغير عن الفترة السابقة (null لو مفيش فترة سابقة للمقارنة).
  final double? changePercent;
  final List<ProductReportCategory> categories;
  final ProductReportPromotions promotions;
  final List<ProductReportLog> logs;
}

/// توزيع الإعلانات على قسم واحد.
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

/// أرقام الترويج (مميز / VIP) في الفترة.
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

/// قرار حديث في سجل التقرير.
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
