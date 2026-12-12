import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';

/// صفحة من قايمة: كام عنصر اتحمّل من الإجمالي، وإزاي الصفحة الجاية تتضاف.
abstract interface class PageData<T> {
  int get loaded;
  int get total;
  T append(T next);
}

typedef PageLoader<T> = Future<Either<Failure, T>> Function(int page);

/// [RemoteCubit] لقايمة بصفحات. لو الفلتر اتغير والصفحة لسه بتحمّل، الرد القديم بيتساب.
class PagedCubit<T extends PageData<T>> extends RemoteCubit<T> {
  PagedCubit(PageLoader<T> loader)
      : _loader = loader,
        super(() => loader(1));

  PageLoader<T> _loader;
  int _page = 1;
  int _generation = 0;

  Future<void> filter(PageLoader<T> loader) {
    _loader = loader;
    return reloadWith(() => loader(1));
  }

  @override
  Future<void> load() {
    _page = 1;
    _generation++;
    return super.load();
  }

  /// بيرجع رسالة الخطأ لو الصفحة الجاية ماحمّلتش.
  Future<String?> loadMore() async {
    final current = data;
    if (current == null || current.loaded >= current.total) return null;
    final generation = _generation;
    final result = await _loader(_page + 1);
    if (isClosed || generation != _generation) return null;
    return result.fold((failure) => failure.message, (next) {
      _page++;
      emit(RemoteLoaded<T>(current.append(next)));
      return null;
    });
  }
}
