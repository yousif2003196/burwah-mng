import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/errors/failures.dart';

/// State of one server read: loading, failed (with the server's message), or
/// loaded. [refreshing] keeps the old data on screen while reloading.
sealed class RemoteState<T> {
  const RemoteState();
}

class RemoteLoading<T> extends RemoteState<T> {
  const RemoteLoading();
}

class RemoteFailed<T> extends RemoteState<T> {
  final String message;
  const RemoteFailed(this.message);
}

class RemoteLoaded<T> extends RemoteState<T> {
  final T data;
  final bool refreshing;
  const RemoteLoaded(this.data, {this.refreshing = false});
}

/// A Cubit for a screen that shows one server read. The loader is a use case
/// or repository call that returns `Either<Failure, T>`; no data is ever made
/// up on the client.
class RemoteCubit<T> extends Cubit<RemoteState<T>> {
  RemoteCubit(this._loader) : super(RemoteLoading<T>());

  Future<Either<Failure, T>> Function() _loader;

  /// Only the latest load may update the state: a slow answer for an old
  /// filter never replaces the new one.
  int _loadId = 0;

  T? get data => switch (state) {
        RemoteLoaded<T>(:final data) => data,
        _ => null,
      };

  /// Swaps the loader (e.g. a new filter) and reloads.
  Future<void> reloadWith(Future<Either<Failure, T>> Function() loader) {
    _loader = loader;
    return load();
  }

  Future<void> load() async {
    final loadId = ++_loadId;
    final current = data;
    emit(current == null ? RemoteLoading<T>() : RemoteLoaded<T>(current, refreshing: true));
    final result = await _loader();
    if (isClosed || loadId != _loadId) return;
    result.fold(
      (failure) => emit(RemoteFailed<T>(failure.message)),
      (value) => emit(RemoteLoaded<T>(value)),
    );
  }
}
