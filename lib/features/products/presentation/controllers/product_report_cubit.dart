import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/features/products/domain/usecases/get_product_report_usecase.dart';
import 'package:barwah_app/features/products/presentation/controllers/product_report_state.dart';

/// Ads supervisor performance report from `api/SupervisorForAd/reports`.
class ProductReportCubit extends Cubit<ProductReportState> {
  ProductReportCubit({required this.getProductReport})
      : super(const ProductReportInitial());

  final GetProductReportUseCase getProductReport;
  int _requestId = 0;

  /// Loads the [period] report (sends [from]/[to] for `custom`). The result of
  /// an older request is ignored.
  Future<void> load(String period, {DateTime? from, DateTime? to}) async {
    final id = ++_requestId;
    emit(ProductReportLoading(period));
    final result = await getProductReport(period, from: from, to: to);
    if (isClosed || id != _requestId) return;
    emit(result.fold(
      (failure) => ProductReportLoadFailure(period, failure.message),
      (report) => ProductReportLoaded(period, report),
    ));
  }
}
