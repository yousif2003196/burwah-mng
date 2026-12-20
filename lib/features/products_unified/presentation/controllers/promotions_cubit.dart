import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/features/products/data/datasources/product_promotion_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/product_promotion_request.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';

/// كل اللي تاب الترويج محتاجه: الطلبات، أماكن VIP، وطلبات حذف إعلانات VIP.
class PromotionsData {
  final List<ProductPromotionRequest> requests;
  final List<VipDeletion> deletions;
  final List<VipGovernorateCount> governorates;

  const PromotionsData({this.requests = const [], this.deletions = const [], this.governorates = const []});

  /// المحافظات اللي فيها أماكن أو شغل (الباقي مالوش لازمة في الشاشة).
  List<VipGovernorateCount> get vipAreas => governorates.where((g) => g.limit > 0 || g.running > 0).toList();
  int get vipRunning => vipAreas.fold(0, (sum, g) => sum + g.running);
  int get vipLimit => vipAreas.fold(0, (sum, g) => sum + g.limit);
}

enum PromotionStage { needsDecision, negotiating, queued, active, archive }

/// العرض اللي بعته المشرف ولسه البائع مردّش = في تفاوض. رد البائع بسعر تاني = محتاج قرار.
/// VIP اتوافق عليه ومستني مكان في بنر محافظته = في الطابور (مدته لسه مابدأتش).
PromotionStage stageOf(ProductPromotionRequest r) {
  final waitingSeller = r.offer != null && r.offer!.isPending && !r.offer!.fromUser;
  return switch (r.status) {
    ProductPromotionStatus.pending => waitingSeller ? PromotionStage.negotiating : PromotionStage.needsDecision,
    ProductPromotionStatus.active => r.adWaiting ? PromotionStage.queued : PromotionStage.active,
    _ => PromotionStage.archive,
  };
}

class PromotionsCubit extends RemoteCubit<PromotionsData> {
  PromotionsCubit({required ProductPromotionApiDataSource promotions, required ProductsUnifiedApi api})
      : super(() => OpsApi.guard(() async {
              final requests = promotions.load();
              final settings = promotions.loadVipSettings();
              final deletions = api.vipDeletions();
              await Future.wait<void>([requests, settings, deletions]);
              return PromotionsData(
                requests: await requests,
                governorates: (await settings).governorates,
                deletions: (await deletions).fold((failure) => throw StateError(failure.message), (rows) => rows),
              );
            }));
}
