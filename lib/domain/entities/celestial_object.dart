import 'enums.dart';

class CelestialObject {
    final String id;
    final String name;
    final ObjectType type;
    final double rightAscension;
    final double declination;
    final double magnitude;
    final double? distanceLy;
    final String? spectralType;
    final String? constellation;
    final double? colorIndex;
    final String? designation;

    CelestialObject({
        required this.id,
        required this.name,
        required this.type,
        required this.rightAscension,
        required this.declination,
        required this.magnitude,
        this.distanceLy,
        this.spectralType,
        this.constellation,
        this.colorIndex,
        this.designation,
    });
}