import '../entities/device_orientation.dart';

abstract class IMotionService {
  Stream<DeviceOrientation> watchOrientation({int fps = 60});

  Future<DeviceOrientation> getCurrentOrientation() {
    return watchOrientation().first;
  }
}