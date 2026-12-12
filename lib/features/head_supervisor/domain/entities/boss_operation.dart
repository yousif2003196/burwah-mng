import 'package:barwah_app/features/head_supervisor/domain/entities/boss_status.dart';

/// Critical operation type: a rejected/suspended ad, an order dispute, or an
/// order report (delivery problem / courier report); for a report,
/// [BossOperation.id] holds the ticket number.
enum BossOperationType { ad, dispute, report, unknown }

/// Filter tab accepted by `orders-and-disputes`.
enum BossOperationFilter {
  all('all'),
  ads('ads'),
  disputes('disputes'),
  reports('reports');

  final String apiValue;
  const BossOperationFilter(this.apiValue);
}

class BossOperation {
  final int id;
  final BossOperationType type;
  final String trackingNumber;
  final String title;
  final String category;
  final String reason;
  final BossStatus status;
  final DateTime? createdAt;

  /// The supervisor who decided on the ad (if recorded).
  final int? supervisorId;
  final String supervisorName;

  /// The responsible department: new products supervisor / used goods
  /// supervisor / delivery disputes.
  final String department;
  final DateTime? decidedAt;
  final String sellerName;
  final double? price;

  /// مدير الحركة المسئول (فاضي = مفيش).
  final String managerName;

  bool get hasSupervisor => supervisorName.isNotEmpty;

  const BossOperation({
    required this.id,
    required this.type,
    required this.trackingNumber,
    required this.title,
    required this.category,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.supervisorId,
    this.supervisorName = '',
    this.department = '',
    this.decidedAt,
    this.sellerName = '',
    this.price,
    this.managerName = '',
  });
}

/// The `orders-and-disputes` response: the total plus the items.
class BossOperationsPage {
  final int totalOperations;
  final List<BossOperation> operations;
  final int page;
  final bool hasMore;

  /// فيه عمليات أكتر من حد السيرفر في الفترة دي.
  final bool truncated;

  /// مديرين الحركة للفلتر: (الرقم، الاسم).
  final List<(int, String)> managers;

  const BossOperationsPage({
    required this.totalOperations,
    required this.operations,
    this.page = 1,
    this.hasMore = false,
    this.truncated = false,
    this.managers = const [],
  });
}
