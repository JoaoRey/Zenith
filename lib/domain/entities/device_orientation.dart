import 'enums.dart';

class DeviceOrientation {
    final double pitch;
    final double roll;
    final double yaw;
    final SensorAccuracy accuracy;

    DeviceOrientation({
        required this.pitch,
        required this.roll,
        required this.yaw,
        required this.accuracy,
    });
}