import '../entities/celestial_object.dart';

abstract class IAstronomyRepository {
    Future<List<CelestialObject>> getSkyObjects({
        required double latitude,
        required double longitude,
    });
}