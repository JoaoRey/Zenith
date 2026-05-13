import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

import '../../domain/entities/device_orientation.dart';
import '../../domain/entities/enums.dart';
import '../../domain/services/i_motion_service.dart';

class MotionServiceImpl implements IMotionService {
  static const double _smoothingFactor = 0.75;
  static const int _sensorBufferSize = 5;

  DeviceOrientation? _smoothedOrientation;
  final List<double> _yawBuffer = [];
  final List<double> _pitchBuffer = [];
  final List<double> _rollBuffer = [];

  @override
  Future<DeviceOrientation> getCurrentOrientation() {
    return watchOrientation().first;
  }

  @override
  Stream<DeviceOrientation> watchOrientation() {
    final controller = StreamController<DeviceOrientation>.broadcast();

    AccelerometerEvent? latestAccelerometer;
    MagnetometerEvent? latestMagnetometer;
    GyroscopeEvent? latestGyroscope;

    StreamSubscription<AccelerometerEvent>? accelerometerSubscription;
    StreamSubscription<MagnetometerEvent>? magnetometerSubscription;
    StreamSubscription<GyroscopeEvent>? gyroscopeSubscription;

    void emitOrientation() {
      final orientation = _buildOrientation(
        accelerometer: latestAccelerometer,
        magnetometer: latestMagnetometer,
        gyroscope: latestGyroscope,
      );

      if (orientation != null && !controller.isClosed) {
        final smoothed = _applySmoothing(orientation);
        controller.add(smoothed);
      }
    }

    controller.onListen = () {
      accelerometerSubscription = accelerometerEventStream().listen((event) {
        latestAccelerometer = event;
        emitOrientation();
      }, onError: controller.addError);

      magnetometerSubscription = magnetometerEventStream().listen((event) {
        latestMagnetometer = event;
        emitOrientation();
      }, onError: controller.addError);

      gyroscopeSubscription = gyroscopeEventStream().listen((event) {
        latestGyroscope = event;
        emitOrientation();
      }, onError: controller.addError);
    };

    controller.onCancel = () async {
      await accelerometerSubscription?.cancel();
      await magnetometerSubscription?.cancel();
      await gyroscopeSubscription?.cancel();
      await controller.close();
    };

    return controller.stream;
  }

  DeviceOrientation? _buildOrientation({
    required AccelerometerEvent? accelerometer,
    required MagnetometerEvent? magnetometer,
    required GyroscopeEvent? gyroscope,
  }) {
    if (accelerometer == null || magnetometer == null) {
      return null;
    }

    final pitchRadians = math.atan2(
      -accelerometer.x,
      math.sqrt((accelerometer.y * accelerometer.y) + (accelerometer.z * accelerometer.z)),
    );

    final rollRadians = math.atan2(accelerometer.y, accelerometer.z);

    final cosPitch = math.cos(pitchRadians);
    final sinPitch = math.sin(pitchRadians);
    final cosRoll = math.cos(rollRadians);
    final sinRoll = math.sin(rollRadians);

    final compensatedX =
        (magnetometer.x * cosPitch) + (magnetometer.z * sinPitch);
    final compensatedY = (magnetometer.x * sinRoll * sinPitch) +
        (magnetometer.y * cosRoll) -
        (magnetometer.z * sinRoll * cosPitch);

    final yawRadians = math.atan2(-compensatedY, compensatedX);

    final pitch = _toDegrees(pitchRadians);
    final roll = _toDegrees(rollRadians);
    final yaw = _normalizeDegrees(_toDegrees(yawRadians));

    return DeviceOrientation(
      pitch: pitch,
      roll: roll,
      yaw: yaw,
      accuracy: _accuracyFor(
        accelerometer: accelerometer,
        magnetometer: magnetometer,
        gyroscope: gyroscope,
      ),
    );
  }

  double _toDegrees(double radians) {
    return radians * 180.0 / math.pi;
  }

  double _normalizeDegrees(double value) {
    var normalized = value % 360.0;
    if (normalized < 0) {
      normalized += 360.0;
    }
    return normalized;
  }

  SensorAccuracy _accuracyFor({
    required AccelerometerEvent accelerometer,
    required MagnetometerEvent magnetometer,
    required GyroscopeEvent? gyroscope,
  }) {
    final hasGyroscope = gyroscope != null;
    final accelMagnitude = math.sqrt(
      (accelerometer.x * accelerometer.x) +
          (accelerometer.y * accelerometer.y) +
          (accelerometer.z * accelerometer.z),
    );
    final magMagnitude = math.sqrt(
      (magnetometer.x * magnetometer.x) +
          (magnetometer.y * magnetometer.y) +
          (magnetometer.z * magnetometer.z),
    );

    if (hasGyroscope && accelMagnitude > 0.1 && magMagnitude > 0.1) {
      return SensorAccuracy.high;
    }

    if (accelMagnitude > 0.1 && magMagnitude > 0.1) {
      return SensorAccuracy.medium;
    }

    return SensorAccuracy.low;
  }

  DeviceOrientation _applySmoothing(DeviceOrientation raw) {
    if (_smoothedOrientation == null) {
      _smoothedOrientation = raw;
      _addToBuffer(_yawBuffer, raw.yaw);
      _addToBuffer(_pitchBuffer, raw.pitch);
      _addToBuffer(_rollBuffer, raw.roll);
      return raw;
    }

    _addToBuffer(_yawBuffer, raw.yaw);
    _addToBuffer(_pitchBuffer, raw.pitch);
    _addToBuffer(_rollBuffer, raw.roll);

    final avgYaw = _circularMean(_yawBuffer);
    final avgPitch = _pitchBuffer.fold(0.0, (a, b) => a + b) / _pitchBuffer.length;
    final avgRoll = _rollBuffer.fold(0.0, (a, b) => a + b) / _rollBuffer.length;

    final smoothedYaw = (_smoothingFactor * avgYaw) + ((1 - _smoothingFactor) * _smoothedOrientation!.yaw);
    final smoothedPitch = (_smoothingFactor * avgPitch) + ((1 - _smoothingFactor) * _smoothedOrientation!.pitch);
    final smoothedRoll = (_smoothingFactor * avgRoll) + ((1 - _smoothingFactor) * _smoothedOrientation!.roll);

    _smoothedOrientation = DeviceOrientation(
      pitch: smoothedPitch,
      roll: smoothedRoll,
      yaw: smoothedYaw,
      accuracy: raw.accuracy,
    );

    return _smoothedOrientation!;
  }

  void _addToBuffer(List<double> buffer, double value) {
    buffer.add(value);
    if (buffer.length > _sensorBufferSize) {
      buffer.removeAt(0);
    }
  }

  double _circularMean(List<double> angles) {
    if (angles.isEmpty) return 0.0;

    double sinSum = 0.0;
    double cosSum = 0.0;

    for (final angle in angles) {
      final rad = angle * math.pi / 180.0;
      sinSum += math.sin(rad);
      cosSum += math.cos(rad);
    }

    final meanRad = math.atan2(sinSum / angles.length, cosSum / angles.length);
    return meanRad * 180.0 / math.pi;
  }
}