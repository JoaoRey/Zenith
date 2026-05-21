import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/motion_service_impl.dart';
import '../../domain/entities/device_orientation.dart';
import '../../domain/services/i_motion_service.dart';

import 'settings_provider.dart';

final motionServiceProvider = Provider<IMotionService>((ref) {
  return MotionServiceImpl();
});

final deviceOrientationProvider = StreamProvider.autoDispose<DeviceOrientation>((ref) {
  final motionService = ref.watch(motionServiceProvider);
  final fps = ref.watch(frameRateProvider);
  return motionService.watchOrientation(fps: fps);
});