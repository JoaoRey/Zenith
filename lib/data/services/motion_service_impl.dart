import 'dart:async';
import 'dart:math' as math;
import 'package:dchs_motion_sensors/dchs_motion_sensors.dart';

import '../../domain/entities/device_orientation.dart';
import '../../domain/entities/enums.dart';
import '../../domain/services/i_motion_service.dart';

class MotionServiceImpl implements IMotionService {

    MotionServiceImpl() {
        // Set the sensor to update 60 times a second for buttery smooth 60fps AR
        motionSensors.absoluteOrientationUpdateInterval = 
            Duration.microsecondsPerSecond ~/ 60;
    }

    @override
    Stream<DeviceOrientation> watchOrientation() {
        return motionSensors.absoluteOrientation.map((event) {
            // Read the raw, shaking Native OS angles (in radians)
            double y = event.yaw;
            double p = event.pitch;
            double r = event.roll;

            // Project angles into a stable 3D sphere to bypass Gimbal Lock
            // This calculates the exact forward vector of the phone's camera
            double Gx = math.cos(y)*math.sin(r) + math.sin(y)*math.sin(p)*math.cos(r);
            double Gy = math.cos(y)*math.sin(p)*math.cos(r) - math.sin(y)*math.sin(r);
            double Gz = math.cos(p)*math.cos(r);

            double azimuth = math.atan2(Gx, Gy) * 180.0 / math.pi;
            azimuth = (360.0 - azimuth) % 360.0;

            double altitude = math.asin(Gz.clamp(-1.0, 1.0)) * 180.0 / math.pi;

            return DeviceOrientation(
                yaw: azimuth,
                pitch: altitude,
                roll: r * 180.0 / math.pi,
                accuracy: SensorAccuracy.high, 
            );
        });
    }

    @override
    Future<DeviceOrientation> getCurrentOrientation() {
        return watchOrientation().first;
    }
}