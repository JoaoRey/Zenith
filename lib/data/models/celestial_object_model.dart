import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';

class CelestialObjectModel extends CelestialObject {
    CelestialObjectModel({
        required super.id,
        required super.name,
        required super.type,
        required super.rightAscension,
        required super.declination,
        required super.magnitude,
    });

    factory CelestialObjectModel.fromJson(Map<String, dynamic> json) {
        ObjectType parseType(String typeStr) {
        switch (typeStr.toLowerCase()) {
            case 'planet': return ObjectType.planet;
            case 'star': return ObjectType.star;
            case 'satellite': return ObjectType.satellite;
            case 'constellation': return ObjectType.constellation;
            default: return ObjectType.star;
        }
    }

    return CelestialObjectModel(
        id: json['id'] as String,
        name: json['name'] as String,
        type: parseType(json['type'] as String),
        // num is used here to safely handle both ints and doubles from JSON
        rightAscension: (json['rightAscension'] as num).toDouble(),
        declination: (json['declination'] as num).toDouble(),
        magnitude: (json['magnitude'] as num).toDouble(),
        );
    }
}