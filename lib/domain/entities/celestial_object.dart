import 'enums.dart';

class CelestialObject {
    final String id;
    final String name;
    final ObjectType type;
    final double rightAscension;
    final double declination;
    final double magnitude;

    CelestialObject({
        required this.id,
        required this.name,
        required this.type,
        required this.rightAscension,
        required this.declination,
        required this.magnitude,
    });
}