import '../entities/device_location.dart';

abstract class ILocationService {
    /// Requests permissions if necessary and returns the user's current GPS coordinates.
    /// Throws an exception if permissions are denied or GPS is disabled.
    Future<DeviceLocation> getCurrentLocation();
}