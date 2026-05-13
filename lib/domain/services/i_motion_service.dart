import '../entities/device_orientation.dart';

abstract class IMotionService {
  Stream<DeviceOrientation> watchOrientation();

  Future<DeviceOrientation> getCurrentOrientation() {
    return watchOrientation().first;
  }
}