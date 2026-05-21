import 'package:flutter_riverpod/flutter_riverpod.dart';

class ConstellationLabelsNotifier extends Notifier<bool> {
  @override
  bool build() => true;
  void toggle(bool value) => state = value;
}

final constellationLabelsProvider = NotifierProvider<ConstellationLabelsNotifier, bool>(() => ConstellationLabelsNotifier());

class HapticFeedbackNotifier extends Notifier<bool> {
  @override
  bool build() => true;
  void toggle(bool value) => state = value;
}

final hapticFeedbackProvider = NotifierProvider<HapticFeedbackNotifier, bool>(() => HapticFeedbackNotifier());

class FrameRateNotifier extends Notifier<int> {
  @override
  int build() => 60;
  void set(int fps) => state = fps;
}

final frameRateProvider = NotifierProvider<FrameRateNotifier, int>(() => FrameRateNotifier());
