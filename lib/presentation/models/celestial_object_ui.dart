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
    switch (type) {
      case ObjectType.constellation:
        return 'THE GREAT BEAR';
      case ObjectType.star:
        return 'SOLAR ENTITY';
      case ObjectType.planet:
        return 'WANDERING BODY';
      case ObjectType.satellite:
        return 'ORBITAL OBJECT';
    }
  }

  String get shortDescription {
    switch (type) {
      case ObjectType.constellation:
        return 'Visible across the northern sky and useful as an orientation marker.';
      case ObjectType.star:
        return 'Bright stellar source with stable visibility in this segment of the sky.';
      case ObjectType.planet:
        return 'A moving target currently near the ecliptic and easy to track.';
      case ObjectType.satellite:
        return 'An orbiting object that can be spotted during selected passes.';
    }
  }
}
