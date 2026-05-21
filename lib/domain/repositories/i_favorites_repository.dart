import '../entities/celestial_object.dart';

abstract class IFavoritesRepository {
  Future<List<CelestialObject>> fetchFavorites();
  Future<void> addFavorite(CelestialObject object);
  Future<void> removeFavorite(String id);
  Future<void> clearFavorites();
}
