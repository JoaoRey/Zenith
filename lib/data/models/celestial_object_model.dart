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
        super.distanceLy,
        super.spectralType,
        super.constellation,
        super.colorIndex,
        super.designation,
    });

    factory CelestialObjectModel.fromJson(Map<String, dynamic> json) {
        final dynamic rawType = json['type'];
        final dynamic rawRightAscension = json['rightAscension'] ?? json['right_ascension'];
        final dynamic rawDeclination = json['declination'];
        final dynamic rawMagnitude = json['magnitude'];

        return CelestialObjectModel(
            id: (json['id'] as String?) ?? 'unknown',
            name: (json['name'] as String?) ?? 'Unknown',
            type: _parseType((rawType as String?)?.toString() ?? 'star'),
            rightAscension: _safeNumToDouble(rawRightAscension),
            declination: _safeNumToDouble(rawDeclination),
            magnitude: _safeNumToDouble(rawMagnitude),
            distanceLy: (json['distanceLy'] as num?)?.toDouble(),
            spectralType: json['spectralType'] as String?,
            constellation: json['constellation'] as String?,
            colorIndex: (json['colorIndex'] as num?)?.toDouble(),
            designation: json['designation'] as String?,
        );
    }

    static double _safeNumToDouble(dynamic value) {
        if (value == null) return 0.0;
        if (value is num) return value.toDouble();
        if (value is String) return double.tryParse(value) ?? 0.0;
        return 0.0;
    }

    factory CelestialObjectModel.fromSqlite(Map<String, dynamic> map) {
        return CelestialObjectModel(
            id: map['id'] as String,
            name: map['name'] as String,
            type: _parseType(map['type'].toString()),
            rightAscension: (map['right_ascension'] as num).toDouble(),
            declination: (map['declination'] as num).toDouble(),
            magnitude: (map['magnitude'] as num).toDouble(),
            distanceLy: map['distance_ly'] != null ? (map['distance_ly'] as num).toDouble() : null,
            spectralType: map['spectral_type'] as String?,
            constellation: map['constellation'] as String?,
            colorIndex: map['color_index'] != null ? (map['color_index'] as num).toDouble() : null,
            designation: map['designation'] as String?,
        );
    }

    Map<String, dynamic> toSqlite({required String lastUpdatedIso}) {
        return {
            'id': id,
            'name': name,
            'type': _typeToString(type),
            'right_ascension': rightAscension,
            'declination': declination,
            'magnitude': magnitude,
            'distance_ly': distanceLy,
            'spectral_type': spectralType,
            'constellation': constellation,
            'color_index': colorIndex,
            'designation': designation,
            'last_updated': lastUpdatedIso,
        };
    }

    static ObjectType _parseType(String typeStr) {
        switch (typeStr.toLowerCase()) {
            case 'planet':
                return ObjectType.planet;
            case 'star':
                return ObjectType.star;
            case 'satellite':
                return ObjectType.satellite;
            case 'constellation':
                return ObjectType.constellation;
            default:
                return ObjectType.star;
        }
    }

    static String _typeToString(ObjectType type) {
        switch (type) {
            case ObjectType.planet:
                return 'planet';
            case ObjectType.star:
                return 'star';
            case ObjectType.satellite:
                return 'satellite';
            case ObjectType.constellation:
                return 'constellation';
        }
    }
}