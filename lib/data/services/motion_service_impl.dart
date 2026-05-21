import 'dart:async';
import 'dart:math' as math;
import 'package:dchs_motion_sensors/dchs_motion_sensors.dart';

import '../../domain/entities/device_orientation.dart';
import '../../domain/entities/enums.dart';
import '../../domain/services/i_motion_service.dart';

class MotionServiceImpl implements IMotionService {

    MotionServiceImpl() {
        // Default to 60fps, will be updated when watchOrientation is called
        motionSensors.absoluteOrientationUpdateInterval = 
            Duration.microsecondsPerSecond ~/ 60;
    }

    @override
    Stream<DeviceOrientation> watchOrientation({int fps = 60}) {
        motionSensors.absoluteOrientationUpdateInterval = 
            Duration.microsecondsPerSecond ~/ fps;

        int lastEmit = 0;
        final throttleMs = fps < 60 ? (1000 ~/ fps) : 0;

        return motionSensors.absoluteOrientation.where((event) {
            if (throttleMs == 0) return true;
            final now = DateTime.now().millisecondsSinceEpoch;
            if (now - lastEmit >= throttleMs) {
                lastEmit = now;
                return true;
            }
            return false;
        }).map((event) {
            // Read the raw, shaking Native OS angles (in radians)
            double y = event.yaw;
            double p = event.pitch;
            double r = event.roll;

            // Project angles into a stable 3D sphere to bypass Gimbal Lock
            // (World space coordinate frame: X = East, Y = North, Z = Up)
            double cx = -math.cos(y) * math.sin(r) - math.sin(y) * math.sin(p) * math.cos(r);
            double cy = -math.sin(y) * math.sin(r) + math.cos(y) * math.sin(p) * math.cos(r);
            double cz = -math.cos(p) * math.cos(r);

            double azimuth = math.atan2(cx, cy) * 180.0 / math.pi;
            azimuth = (azimuth + 360.0) % 360.0;

            double altitude = math.asin(cz.clamp(-1.0, 1.0)) * 180.0 / math.pi;

            return DeviceOrientation(
                yaw: azimuth,
                pitch: altitude,
                roll: 0.0,
                // roll: r * 180.0 / math.pi,
                accuracy: SensorAccuracy.high, 
            );
        });
    }

    @override
    Future<DeviceOrientation> getCurrentOrientation() {
        return watchOrientation().first;
    }
}