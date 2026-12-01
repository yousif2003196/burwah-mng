import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dio/dio.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/features/products/data/datasources/product_review_api_data_source.dart';
import 'package:barwah_app/features/products/data/datasources/product_review_data_source.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/products/data/datasources/product_category_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/product_review.dart';
import 'package:barwah_app/features/products/domain/entities/product_supervisor_audit_entry.dart';
import 'package:barwah_app/features/products/domain/repositories/product_supervisor_audit_repository.dart';
import 'package:barwah_app/features/products/domain/usecases/change_product_review_status_usecase.dart';
import 'package:barwah_app/features/products/domain/usecases/get_product_review_usecase.dart';
import 'package:barwah_app/features/products/domain/usecases/get_product_reviews_usecase.dart';
import 'package:barwah_app/features/products/domain/usecases/update_product_review_usecase.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_review_state.dart';

class ProductReviewCubit extends Cubit<ProductReviewState> {
  final GetProductReviewsUseCase getProductReviews;
  final ChangeProductReviewStatusUseCase changeProductReviewStatus;
  final UpdateProductReviewUseCase updateProductReview;

  /// Full ad details (`GET ad/{id}`); null in demo mode.
  final GetProductReviewUseCase? getProductReview;
  final ProductSupervisorAuditRepository? auditRepository;

  /// Loads the backend categories (null in demo mode).
  final Future<List<ProductCategoryOption>> Function()? categoryLoader;

  ProductReviewCubit({
    required this.getProductReviews,
    required this.changeProductReviewStatus,
    required this.updateProductReview,
    this.getProductReview,
    this.auditRepository,
    this.categoryLoader,
  }) : super(const ProductReviewInitial()) {
    if (AuthSession.isSignedIn) {
      // إعلان جديد = إشعار لحظي، وتحديث دوري احتياطي لو الاتصال وقع.
      // كل تحديث بيجيب 4 حالات، فالاحتياطي كل دقيقتين بس (الإشعار اللحظي هو الأساس)،
      // ومش بيشتغل والتطبيق في الخلفية.
      _live = RealtimeHub.instance.notifications
          .where((n) => n.type == 'ad_review')
          .listen((_) => refresh());
      _timer = Timer.periodic(const Duration(minutes: 2), (_) {
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
          refresh();
        }
      });
    }
  }

  /// The last failure message (from the server when available) so the screen
  /// shows it instead of a generic one.
  String? lastError;

  ProductReviewApiDataSource? get _api {
    final source = sl<ProductReviewDataSource>();
    return source is ProductReviewApiDataSource ? source : null;
  }

  /// Whether older ads exist on the server for this status.
  bool hasMore(ProductReviewStatus status) => _api?.hasMore(status) ?? false;

  bool _loadingMore = false;

  Future<void> loadMore(ProductReviewStatus status) async {
    final api = _api;
    if (api == null || _loadingMore) return;
    _loadingMore = true;
    try {
      api.addPage(status);
      await refresh();
    } finally {
      _loadingMore = false;
    }
  }

  /// Asks the advertiser to edit: the ad goes back to them with the reason and
  /// waits for the edit.
  Future<bool> requestEdit(String id, String reason) async {
    final current = state;
    final adId = int.tryParse(id);
    if (current is! ProductReviewLoaded || adId == null) return false;
    try {
      await sl<ApiConsumer>(instanceName: 'berwah').post<Object>(
        ApiEndpoints.adRequestEdit(adId),
        data: {'reason': reason},
      );
    } on DioException catch (error) {
      lastError = ProductReviewApiFailure.from(error, 'تعذر إرسال طلب التعديل.').message;
      return false;
    }
    lastError = null;
    if (isClosed) return true;
    emit(current.copyWith(reviews: [
      for (final review in current.reviews)
        review.id == id
            ? review.copyWith(
                status: ProductReviewStatus.pending,
                decisionNote: 'طلب تعديل: $reason',
                editRequested: true,
              )
            : review,
    ]));
    return true;
  }

  StreamSubscription<RealtimeNotification>? _live;
  Timer? _timer;
  bool _refreshing = false;

  /// إجماليات السيرفر من `GET SupervisorForAd/stats`. القوايم بتتحمّل 100 من
  /// كل حالة بس، فالعد منها كان بيقف عند 100. أسماء الحقول مش موثقة في
  /// Swagger، فبندوّر على أول رقم اسمه فيه pending / approved.
  Future<({int? pending, int? approved})> _loadStats() async {
    if (categoryLoader == null) return (pending: null, approved: null);
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>(ApiEndpoints.adStats);
      final body = response.data;
      final data = body is Map && body['data'] is Map ? body['data'] : body;
      if (data is! Map) return (pending: null, approved: null);
      int? pick(String word) {
        for (final entry in data.entries) {
          final key = '${entry.key}'.toLowerCase();
          if (key.contains(word) &&
              !key.contains('today') &&
              !key.contains('week') &&
              !key.contains('month') &&
              entry.value is num) {
            return (entry.value as num).toInt();
          }
        }
        return null;
      }

      return (pending: pick('pending'), approved: pick('approved'));
    } on Object catch (error) {
      debugPrint('ProductReview stats unavailable: $error');
      return (pending: null, approved: null);
    }
  }

  int _loadedApproved(List<ProductReview> reviews) => reviews
      .where((r) => !r.isPromoted && r.status == ProductReviewStatus.approved)
      .length;

  @override
  Future<void> close() {
    _live?.cancel();
    _timer?.cancel();
    return super.close();
  }

  /// Refreshes without a loading screen and without losing the filters.
  Future<void> refresh() async {
    final current = state;
    if (current is! ProductReviewLoaded) {
      if (state is! ProductReviewLoading) await loadReviews();
      return;
    }
    if (_refreshing) return;
    _refreshing = true;
    try {
      final statsFuture = _loadStats();
      var reviews = await getProductReviews();
      final stats = await statsFuture;
      final names = {for (final c in current.categories) c.id: c.name};
      reviews = [
        for (final review in reviews)
          names[review.categoryId] == null || review.categoryName != null
              ? review
              : review.copyWith(categoryName: names[review.categoryId]),
      ];
      if (isClosed) return;
      final latest = state;
      emit((latest is ProductReviewLoaded ? latest : current).copyWith(
        reviews: reviews,
        approvedCount: categoryLoader != null
            ? stats.approved ?? _loadedApproved(reviews)
            : current.approvedCount,
        pendingTotal: stats.pending,
        clearPendingTotal: stats.pending == null,
      ));
    } catch (error) {
      debugPrint('ProductReview refresh failed: $error');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> loadReviews() async {
    emit(const ProductReviewLoading());
    try {
      final statsFuture = _loadStats();
      var reviews = await getProductReviews();
      final stats = await statsFuture;
      var categories = const <ProductCategoryOption>[];
      final loader = categoryLoader;
      if (loader != null) {
        try {
          categories = await loader();
          final names = {for (final c in categories) c.id: c.name};
          reviews = [
            for (final review in reviews)
              names[review.categoryId] == null || review.categoryName != null
                  ? review
                  : review.copyWith(categoryName: names[review.categoryId]),
          ];
        } catch (_) {
          // Categories are optional: continue with the list without them.
        }
      }
      emit(ProductReviewLoaded(
        reviews: reviews,
        approvedCount: categoryLoader != null
            ? stats.approved ?? _loadedApproved(reviews)
            : _loadedApproved(reviews),
        pendingTotal: stats.pending,
        categories: categories,
      ));
    } catch (error) {
      debugPrint('ProductReview load failed: $error');
      emit(ProductReviewError(
        ProductReviewFailure.loading,
        message: error is DioException
            ? ProductReviewApiFailure.from(error, 'تعذر تحميل الإعلانات.').message
            : null,
      ));
    }
  }

  /// Fetches the ad's full details (specs, quantity and seller) and updates its
  /// copy in the list. Returns null when that fails, so the list data stays
  /// shown.
  Future<ProductReview?> loadDetails(String id) async {
    final loader = getProductReview;
    if (loader == null) return null;
    try {
      var review = await loader(id);
      final current = state;
      if (current is ProductReviewLoaded && !isClosed) {
        final names = {for (final c in current.categories) c.id: c.name};
        final categoryName = names[review.categoryId];
        if (categoryName != null && review.categoryName == null) {
          review = review.copyWith(categoryName: categoryName);
        }
        emit(current.copyWith(reviews: [
          for (final item in current.reviews) item.id == id ? review : item,
        ]));
      }
      return review;
    } catch (error) {
      debugPrint('ProductReview details load failed: $error');
      return null;
    }
  }

  void setSearchQuery(String query) {
    final current = state;
    if (current is ProductReviewLoaded) {
      emit(current.copyWith(searchQuery: query));
    }
  }

  void setCategoryFilter(ProductCategory? category) {
    final current = state;
    if (current is ProductReviewLoaded) {
      emit(
        current.copyWith(
          categoryFilter: category,
          clearCategoryFilter: category == null,
        ),
      );
    }
  }

  void setCategoryIdFilter(int? categoryId) {
    final current = state;
    if (current is ProductReviewLoaded) {
      emit(
        current.copyWith(
          categoryIdFilter: categoryId,
          clearCategoryIdFilter: categoryId == null,
        ),
      );
    }
  }

  Future<bool> updateDetails(ProductReview review) async {
    final current = state;
    if (current is! ProductReviewLoaded) return false;

    try {
      final updated = await updateProductReview(review);
      await auditRepository?.recordEntry(
        ProductSupervisorAuditEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          actionKey: 'product_details_updated',
          subject: updated.titleAr,
          details: updated.reference,
          occurredAt: DateTime.now(),
        ),
      );
      final reviews = current.reviews
          .map((item) => item.id == review.id ? updated : item)
          .toList();
      emit(current.copyWith(reviews: reviews));
      return true;
    } catch (error) {
      debugPrint('ProductReview save failed: $error');
      // Keep the list as is and show the reason instead of turning the whole
      // screen into an error.
      lastError = error is ProductReviewApiFailure ? error.message : null;
      return false;
    }
  }

  Future<bool> updateStatus({
    required String id,
    required ProductReviewStatus status,
    String? decisionNote,
    bool merchantNotificationRequested = false,
  }) async {
    final current = state;
    if (current is! ProductReviewLoaded) return false;

    final before = current.reviews.where((r) => r.id == id).firstOrNull?.status;
    try {
      final updated = await changeProductReviewStatus(
        id: id,
        status: status,
        decisionNote: decisionNote,
        merchantNotificationRequested: merchantNotificationRequested,
      );
      await auditRepository?.recordEntry(
        ProductSupervisorAuditEntry(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          actionKey: 'product_${status.name}',
          subject: updated.titleAr,
          details: [
            updated.reference,
            if (decisionNote?.isNotEmpty == true) decisionNote!,
          ].join(' • '),
          occurredAt: DateTime.now(),
        ),
      );
      final reviews = current.reviews
          .map((review) => review.id == id ? updated : review)
          .toList();
      // الإجماليات تتظبط محليًا لحد التحديث الجاي من السيرفر.
      var approved = current.approvedCount;
      if (before == ProductReviewStatus.approved) approved--;
      if (status == ProductReviewStatus.approved) approved++;
      var pending = current.pendingTotal;
      if (pending != null) {
        if (before == ProductReviewStatus.pending) pending--;
        if (status == ProductReviewStatus.pending) pending++;
      }
      final latest = state;
      emit(
        (latest is ProductReviewLoaded ? latest : current).copyWith(
          reviews: reviews,
          approvedCount: approved < 0 ? 0 : approved,
          pendingTotal: pending == null || pending < 0 ? 0 : pending,
          clearPendingTotal: pending == null,
        ),
      );
      return true;
    } catch (error) {
      debugPrint('ProductReview update failed: $error');
      lastError = error is ProductReviewApiFailure ? error.message : null;
      return false;
    }
  }
}
