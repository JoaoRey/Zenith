import '../entities/celestial_object.dart';

abstract class IAstronomyRepository {
    /// Returns stars+planets from assets/API with local cache support.
    Future<List<CelestialObject>> getSkyObjects({
        required double latitude,
        required double longitude,
    });
}