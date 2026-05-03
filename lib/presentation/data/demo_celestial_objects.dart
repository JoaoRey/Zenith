import '../../domain/entities/celestial_object.dart';
import '../../domain/entities/enums.dart';

final demoCelestialObjects = <CelestialObject>[
  CelestialObject(
    id: 'ursa-major',
    name: 'Ursa Major',
    type: ObjectType.constellation,
    rightAscension: 165.3,
    declination: 54.8,
    magnitude: 1.45,
  ),
  CelestialObject(
    id: 'orion',
    name: 'Orion',
    type: ObjectType.constellation,
    rightAscension: 88.8,
    declination: 7.4,
    magnitude: 0.45,
  ),
  CelestialObject(
    id: 'sirius',
    name: 'Sirius A',
    type: ObjectType.star,
    rightAscension: 101.3,
    declination: -16.7,
    magnitude: -1.46,
  ),
  CelestialObject(
    id: 'mars',
    name: 'Mars',
    type: ObjectType.planet,
    rightAscension: 45.0,
    declination: 18.5,
    magnitude: -0.12,
  ),
];
