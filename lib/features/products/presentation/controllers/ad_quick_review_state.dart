import 'package:barwah_app/features/products/domain/entities/product_review.dart';

abstract class AdQuickReviewState {
  const AdQuickReviewState();
}

class AdQuickReviewLoading extends AdQuickReviewState {
  const AdQuickReviewLoading();
}

class AdQuickReviewLoadFailure extends AdQuickReviewState {
  const AdQuickReviewLoadFailure();
}

class AdQuickReviewLoaded extends AdQuickReviewState {
  final ProductReview review;

  /// A decision in progress: decision buttons are disabled until it ends.
  final bool busy;

  const AdQuickReviewLoaded(this.review, {this.busy = false});
}
