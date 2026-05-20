import 'package:flutter/material.dart';

import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';

extension CelestialObjectUi on CelestialObject {
  IconData get icon {
    switch (type) {
      case ObjectType.planet:
        return Icons.public;
      case ObjectType.star:
        return Icons.brightness_7;
      case ObjectType.satellite:
        return Icons.satellite_alt;
      case ObjectType.constellation:
        return Icons.auto_awesome;
    }
  }

  Color get accentColor {
    switch (type) {
      case ObjectType.planet:
        return const Color(0xFFFF8B6B);
      case ObjectType.star:
        return const Color(0xFFF2D06B);
      case ObjectType.satellite:
        return const Color(0xFFB7E4FF);
      case ObjectType.constellation:
        return const Color(0xFF78DFFF);
    }
  }

  String get categoryLabel {
    switch (type) {
      case ObjectType.planet:
        return 'Planet';
      case ObjectType.star:
        return 'Star';
      case ObjectType.satellite:
        return 'Satellite';
      case ObjectType.constellation:
        return 'Constellation';
    }
  }

  String get headline {
    if (constellation != null && constellation!.isNotEmpty) {
      return "CONSTELLATION ${constellation!.toUpperCase()}";
    }
    return categoryLabel.toUpperCase();
  }

  String get shortDescription {
    if (type == ObjectType.star && spectralType != null && distanceLy != null) {
      return '$name is a class $spectralType star located $distanceLy lightyears away in the constellation of $constellation';
    } else if (type == ObjectType.planet) {
      return '$name is a planetary body in our solar system';
    } else if (type == ObjectType.satellite) {
      return '$name is an orbiting satellite';
    } else if (type == ObjectType.constellation) {
      return '$name is a prominent constellation in the sky';
    }
    return 'A celestial object located at RA: ${rightAscension.toStringAsFixed(2)}, Dec: ${declination.toStringAsFixed(2)}';
  }

  String get formattedDistance {
    if (distanceLy == null) return 'Unknown';
    if (type == ObjectType.planet || id == 'sun') {
        final au = distanceLy! / 0.0000158125;
        return '${au.toStringAsFixed(2)} AU';
    } else if (id == 'moon') {
        final km = distanceLy! * 9460730472580.0;
        return '${km.toStringAsFixed(0)} km';
    } else {
        return '${distanceLy!.toStringAsFixed(2)} ly';
    }
  }

  String get distanceUnitLabel {
    if (type == ObjectType.planet || id == 'sun') return 'ASTRO. UNITS';
    if (id == 'moon') return 'KILOMETERS';
    return 'LIGHTYEARS';
  }
}
