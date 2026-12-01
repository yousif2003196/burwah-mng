import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_ad.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/usecases/get_wasalny_ads_usecase.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/usecases/update_wasalny_ad_status_usecase.dart';

sealed class WasalnyAdsState {
  const WasalnyAdsState();
}

class WasalnyAdsLoading extends WasalnyAdsState {
  const WasalnyAdsLoading();
}

class WasalnyAdsLoadFailure extends WasalnyAdsState {
  final Object error;

  const WasalnyAdsLoadFailure(this.error);
}

class WasalnyAdsLoaded extends WasalnyAdsState {
  final List<WasalnyAd> ads;

  const WasalnyAdsLoaded(this.ads);
}

class WasalnyAdsCubit extends Cubit<WasalnyAdsState> {
  final GetWasalnyAdsUseCase getAds;
  final UpdateWasalnyAdStatusUseCase updateAdStatus;

  /// يجيب إعلان واحد من السيرفر لو مش في القائمة المحمّلة.
  final Future<WasalnyAd> Function(String id)? loadOne;

  WasalnyAdsCubit({
    required this.getAds,
    required this.updateAdStatus,
    this.loadOne,
  }) : super(const WasalnyAdsLoading());

  /// الإعلان من القائمة، ولو مش فيها من السيرفر مباشرة.
  Future<WasalnyAd?> findAd(String id) async {
    final current = state;
    if (current is WasalnyAdsLoaded) {
      for (final ad in current.ads) {
        if (ad.id == id) return ad;
      }
    }
    final fetch = loadOne;
    if (fetch == null) return null;
    try {
      return await fetch(id);
    } catch (_) {
      return null;
    }
  }

  Future<void> loadAds() async {
    emit(const WasalnyAdsLoading());
    try {
      emit(WasalnyAdsLoaded(await getAds()));
    } catch (error) {
      emit(WasalnyAdsLoadFailure(error));
    }
  }

  /// Refreshes the list without a loading screen (for pull-to-refresh).
  Future<void> refresh() async {
    try {
      emit(WasalnyAdsLoaded(await getAds()));
    } catch (_) {
      // Keep the current list as is if the refresh fails.
    }
  }

  /// Server message for the last failed decision, if any.
  String? lastError;

  Future<bool> decide({
    required String id,
    required WasalnyAdStatus status,
    String? decisionNote,
  }) async {
    final current = state;
    if (current is! WasalnyAdsLoaded) return false;
    lastError = null;
    try {
      final updated = await updateAdStatus(
        id: id,
        status: status,
        decisionNote: decisionNote,
      );
      emit(
        WasalnyAdsLoaded([
          for (final ad in current.ads) ad.id == id ? updated : ad,
        ]),
      );
      return true;
    } catch (error) {
      // The list stays as is and the server's rejection reason is shown.
      final body = error is DioException ? error.response?.data : null;
      final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
      lastError = message.isEmpty ? null : message;
      return false;
    }
  }
}