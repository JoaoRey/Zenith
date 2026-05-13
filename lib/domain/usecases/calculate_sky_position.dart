import 'dart:math' as math;
import '../entities/local_sky_position.dart';

class CalculateSkyPositionUseCase {
    /// Converts celestial RA/Dec into local compass Altitude/Azimuth
    LocalSkyPosition execute({
        required double rightAscension, // in degrees (0 - 360)
        required double declination,    // in degrees (-90 to +90)
        required double latitude,       // user's GPS latitude
        required double longitude,      // user's GPS longitude
        required DateTime utcTime,      // True NTP time in UTC
    }) {
        // Convert inputs to Radians for Dart's math library
        final double latRad = _toRadians(latitude);
        final double decRad = _toRadians(declination);

        // Calculate Julian Date (J2000 epoch)
        // A simplified algorithm valid for dates between 1901 and 2099
        final double d = utcTime.difference(DateTime.utc(2000, 1, 1, 12)).inSeconds / 86400.0;

        // https://www2.arnes.si/~gljsentvid10/sidereal.htm
        // Calculate Local Sidereal Time (LST) in degrees
        // 280.46061837 is the Greenwich Mean Sidereal Time at J2000
        // 360.98564736629 is the Earth's rotation per day
        double lstDegrees = 280.46061837 + (360.98564736629 * d) + longitude;
        lstDegrees = _normalizeDegrees(lstDegrees);

        // Calculate Hour Angle (HA) in degrees, then convert to radians
        double haDegrees = lstDegrees - rightAscension;
        haDegrees = _normalizeDegrees(haDegrees);
        final double haRad = _toRadians(haDegrees);

        // Spherical Trigonometry: Calculate Altitude
        final double sinAlt = (math.sin(decRad) * math.sin(latRad)) +
                              (math.cos(decRad) * math.cos(latRad) * math.cos(haRad));
        final double altRad = math.asin(sinAlt);
        final double altitude = _toDegrees(altRad);

        // Spherical Trigonometry: Calculate Azimuth
        final double cosAz = (math.sin(decRad) - (math.sin(latRad) * sinAlt)) /
                             (math.cos(latRad) * math.cos(altRad));

        // Handle floating point errors just outside [-1, 1] bounds
        double safeCosAz = cosAz.clamp(-1.0, 1.0);
        double azRad = math.acos(safeCosAz);

        // Adjust Azimuth based on Hour Angle
        if (math.sin(haRad) > 0) {
            azRad = (2 * math.pi) - azRad;
        }

        final double azimuth = _normalizeDegrees(_toDegrees(azRad));

        return LocalSkyPosition(
            altitude: altitude,
            azimuth: azimuth,
        );
    }

    // --- Helpers ---
    double _toRadians(double degrees) => degrees * math.pi / 180.0;
    double _toDegrees(double radians) => radians * 180.0 / math.pi;
    
    double _normalizeDegrees(double degrees) {
        double res = degrees % 360.0;
        if (res < 0) res += 360.0;
        return res;
    }
}