import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/favorites_repository_impl.dart';
import '../../domain/entities/celestial_object.dart';
import '../../domain/repositories/i_favorites_repository.dart';
import 'sync_provider.dart';

final favoritesRepositoryProvider = Provider<IFavoritesRepository>((ref) {
  return FavoritesRepositoryImpl();
});

final favoritesControllerProvider = AsyncNotifierProvider<FavoritesController, List<CelestialObject>>(
  FavoritesController.new,
);

class FavoritesController extends AsyncNotifier<List<CelestialObject>> {
  late final IFavoritesRepository _repository;

  @override
  Future<List<CelestialObject>> build() async {
    _repository = ref.watch(favoritesRepositoryProvider);
    return _repository.fetchFavorites();
  }

  bool isFavorite(String id) {
    return state.value?.any((item) => item.id == id) ?? false;
  }

  Future<void> toggleFavorite(CelestialObject object) async {
    final current = state.value ?? const <CelestialObject>[];
    final exists = current.any((item) => item.id == object.id);
    final updated = exists
        ? current.where((item) => item.id != object.id).toList(growable: false)
        : <CelestialObject>[object, ...current];

    state = AsyncData(updated);

    try {
      if (exists) {
        await _repository.removeFavorite(object.id);
        await ref.read(syncServiceProvider).syncFavoriteRemoved(object.id);
      } else {
        await _repository.addFavorite(object);
        await ref.read(syncServiceProvider).syncFavoriteAdded(object);
      }
    } catch (error, stack) {
      state = AsyncData(current);
      Error.throwWithStackTrace(error, stack);
    }
  }

  Future<void> refreshFavorites() async {
    state = const AsyncLoading();
    state = AsyncData(await _repository.fetchFavorites());
  }

  void clearLocalState() {
    state = const AsyncData([]);
  }
}
