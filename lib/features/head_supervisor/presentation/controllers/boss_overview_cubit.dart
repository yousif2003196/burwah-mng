import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';
import 'package:barwah_app/features/head_supervisor/domain/usecases/get_boss_operations_usecase.dart';
import 'package:barwah_app/features/head_supervisor/domain/usecases/get_merchant_complaints_usecase.dart';
import 'package:barwah_app/features/head_supervisor/domain/usecases/get_provider_escalations_usecase.dart';
import 'package:barwah_app/features/head_supervisor/domain/usecases/get_service_escalations_usecase.dart';
import 'package:barwah_app/features/head_supervisor/domain/usecases/get_used_complaint_escalations_usecase.dart';
import 'package:barwah_app/features/head_supervisor/presentation/controllers/boss_load_state.dart';

/// Source of an item awaiting the executive manager' decision.
enum BossDecisionKind {
  serviceRequest,
  provider,
  usedComplaint,
  merchantComplaint,

  /// An escalation from the new products / merchants / services complaints
  /// supervisors.
  supervisorEscalation,

  /// عملية حرجة من "كل الطلبات": إعلان مرفوض/معلق، نزاع توصيل، أو بلاغ طلب.
  operation,

  /// طلب مناديب في مكان مفيهوش مشرف مناديب (انضمام أو مستند، مراجعة تسليم،
  /// دفع عند الاستلام، طلب متأخر): القرار عند المدير التنفيذي.
  courier,
}

/// طلب مناديب واقف عند المدير التنفيذي (من `BossOfSupervisor/courier-pending`).
class BossCourierPending {
  /// courier_application / courier_review / cod_approval / stale_courier_order.
  final String type;
  final int refId;
  final String title;
  final String message;

  const BossCourierPending({
    required this.type,
    required this.refId,
    required this.title,
    required this.message,
  });

  factory BossCourierPending.fromJson(Map<String, dynamic> json) =>
      BossCourierPending(
        type: '${json['type'] ?? ''}',
        refId: int.tryParse('${json['refId'] ?? ''}') ?? 0,
        title: '${json['title'] ?? ''}',
        message: '${json['message'] ?? ''}',
      );
}

/// One item in "needs your decision now".
class BossDecisionItem {
  final BossDecisionKind kind;
  final int id;
  final String title;
  final String subtitle;
  final DateTime? createdAt;

  /// العنصر الأصلي (مثلًا [MerchantComplaintSummary]) عشان يتفتح مباشرة.
  final Object? source;

  const BossDecisionItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.createdAt,
    this.source,
  });
}

/// "Overview" indicators that need the executive manager' decision.
class BossOverviewSnapshot {
  /// Everything awaiting their decision: escalations + open complaints.
  final int pendingDecisions;
  final int openComplaints;
  final List<BossDecisionItem> latestItems;

  /// Sources that failed to load (the rest are shown normally).
  final int failedSources;

  const BossOverviewSnapshot({
    required this.pendingDecisions,
    required this.openComplaints,
    required this.latestItems,
    required this.failedSources,
  });
}

typedef BossOverviewState = BossLoadState<BossOverviewSnapshot>;

/// Collects everything awaiting the executive manager' decision across
/// departments: suspicious service requests, raised service providers,
/// escalated used-goods complaints, and open complaints.
class BossOverviewCubit extends Cubit<BossOverviewState> {
  BossOverviewCubit({
    required this.getServiceEscalations,
    required this.getProviderEscalations,
    required this.getUsedComplaintEscalations,
    required this.getComplaints,
    this.escalations,
    this.getOperations,
    this.getCourierPending,
  }) : super(const BossLoading());

  final GetServiceEscalationsUseCase getServiceEscalations;
  final GetProviderEscalationsUseCase getProviderEscalations;
  final GetUsedComplaintEscalationsUseCase getUsedComplaintEscalations;
  final GetMerchantComplaintsUseCase getComplaints;
  final SupervisorEscalationsApi? escalations;
  final GetBossOperationsUseCase? getOperations;

  /// طلبات المناديب اللي عند المدير التنفيذي (الأماكن اللي مفيهاش مشرف مناديب).
  final Future<List<Map<String, dynamic>>> Function()? getCourierPending;
  int _requestId = 0;

  /// Number of items shown on the dashboard.
  static const visibleItems = 5;

  Future<void> load() async {
    final id = ++_requestId;
    if (state is! BossLoaded<BossOverviewSnapshot>) emit(const BossLoading());

    final results = await Future.wait<Either<Failure, List<BossDecisionItem>>>([
      _map(getServiceEscalations(), (items) => [
            for (final item in items)
              BossDecisionItem(
                kind: BossDecisionKind.serviceRequest,
                id: item.id,
                title: item.subCategory.isEmpty
                    ? 'طلب خدمة #${item.id}'
                    : '${item.subCategory} #${item.id}',
                subtitle: item.referralReason.isNotEmpty
                    ? item.referralReason
                    : item.client,
                createdAt: null,
              ),
          ]),
      _map(getProviderEscalations(), (items) => [
            for (final item in items)
              BossDecisionItem(
                kind: BossDecisionKind.provider,
                id: item.providerId,
                title: item.name.isEmpty ? 'مقدم خدمة #${item.providerId}' : item.name,
                subtitle: item.reason.isNotEmpty ? item.reason : item.businessType,
                createdAt: item.at,
              ),
          ]),
      _map(getUsedComplaintEscalations(), (items) => [
            for (final item in items)
              BossDecisionItem(
                kind: BossDecisionKind.usedComplaint,
                id: item.complaintId,
                title: item.title.isEmpty ? 'شكوى #${item.complaintId}' : item.title,
                subtitle: item.reason.isNotEmpty ? item.reason : item.buyerName,
                createdAt: null,
              ),
          ]),
      _map(getComplaints(), (items) => [
            for (final item in items)
              if (!item.status.isFinal)
                BossDecisionItem(
                  kind: BossDecisionKind.merchantComplaint,
                  id: item.id,
                  title: item.title.isEmpty ? item.code : item.title,
                  subtitle: item.complainant,
                  createdAt: item.createdAt,
                  source: item,
                ),
          ]),
      _supervisorEscalations(),
      _operations(),
      _couriers(),
    ]);
    if (isClosed || id != _requestId) return;

    final failures = results.where((result) => result.isLeft()).toList();
    if (failures.length == results.length) {
      emit(BossLoadFailure(failures.first.fold((f) => f.message, (_) => '')));
      return;
    }

    final all = [
      for (final result in results)
        ...result.getOrElse(() => const <BossDecisionItem>[]),
    ];
    final complaints = results[3].getOrElse(() => const <BossDecisionItem>[]);
    // Newest first; items without a date come after dated ones.
    all.sort((a, b) {
      final at = a.createdAt, bt = b.createdAt;
      if (at == null && bt == null) return 0;
      if (at == null) return 1;
      if (bt == null) return -1;
      return bt.compareTo(at);
    });
    emit(BossLoaded(BossOverviewSnapshot(
      pendingDecisions: all.length,
      openComplaints: complaints.length,
      latestItems: all.take(visibleItems).toList(),
      failedSources: failures.length,
    )));
  }

  /// نفس قايمة تبويب "كل الطلبات"، عشان رقم "بانتظار قرارك" يطابق اللي هيلاقيه هناك.
  Future<Either<Failure, List<BossDecisionItem>>> _operations() async {
    final call = getOperations;
    if (call == null) return const Right([]);
    return _map(
      call().then((result) => result.map((page) => page.operations)),
      (items) => [
        for (final op in items)
          BossDecisionItem(
            kind: BossDecisionKind.operation,
            id: op.id,
            title: op.title.isEmpty ? op.trackingNumber : op.title,
            subtitle: op.department.isNotEmpty ? op.department : op.category,
            createdAt: op.createdAt,
            source: op,
          ),
      ],
    );
  }

  Future<Either<Failure, List<BossDecisionItem>>> _couriers() async {
    final call = getCourierPending;
    if (call == null) return const Right([]);
    try {
      final rows = await call();
      final items = <BossDecisionItem>[];
      for (final row in rows) {
        final item = BossCourierPending.fromJson(row);
        if (item.refId <= 0) continue;
        items.add(BossDecisionItem(
          kind: BossDecisionKind.courier,
          id: item.refId,
          title: item.title,
          subtitle: item.message,
          createdAt: DateTime.tryParse('${row['createdAt'] ?? ''}')?.toLocal(),
          source: item,
        ));
      }
      return Right(items);
    } catch (error) {
      return Left(ServerFailure(error.toString()));
    }
  }

  Future<Either<Failure, List<BossDecisionItem>>> _supervisorEscalations() async {
    final api = escalations;
    if (api == null || !SupervisorEscalationsApi.headCanUse) return const Right([]);
    try {
      final items = await api.pending();
      return Right([
        for (final item in items)
          BossDecisionItem(
            kind: BossDecisionKind.supervisorEscalation,
            id: item.id,
            title: item.title.isEmpty ? 'تصعيد #${item.id}' : item.title,
            subtitle: '${item.departmentName} • ${item.supervisorName}',
            createdAt: item.createdAt,
          ),
      ]);
    } catch (error) {
      return Left(ServerFailure(error.toString()));
    }
  }

  static Future<Either<Failure, List<BossDecisionItem>>> _map<T>(
    Future<Either<Failure, List<T>>> call,
    List<BossDecisionItem> Function(List<T> items) toItems,
  ) async {
    try {
      final result = await call;
      return result.map(toItems);
    } catch (error) {
      return Left(ServerFailure(error.toString()));
    }
  }
}
