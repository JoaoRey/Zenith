import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sync_provider.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError();
});

class ConstellationLabelsNotifier extends Notifier<bool> {
  static const _key = 'setting_constellation_labels';
  
  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(_key) ?? true;
  }
  
  void toggle(bool value, {bool sync = true}) {
    state = value;
    ref.read(sharedPreferencesProvider).setBool(_key, value);
    if (sync) {
      ref.read(syncServiceProvider).syncSetting('constellationLabels', value);
    }
  }
}

final constellationLabelsProvider = NotifierProvider<ConstellationLabelsNotifier, bool>(() => ConstellationLabelsNotifier());

class HapticFeedbackNotifier extends Notifier<bool> {
  static const _key = 'setting_haptic_feedback';
  
  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(_key) ?? true;
  }
  
  void toggle(bool value, {bool sync = true}) {
    state = value;
    ref.read(sharedPreferencesProvider).setBool(_key, value);
    if (sync) {
      ref.read(syncServiceProvider).syncSetting('hapticFeedback', value);
    }
  }
}

final hapticFeedbackProvider = NotifierProvider<HapticFeedbackNotifier, bool>(() => HapticFeedbackNotifier());

class FrameRateNotifier extends Notifier<int> {
  static const _key = 'setting_frame_rate';
  
  @override
  int build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getInt(_key) ?? 60;
  }
  
  void set(int fps, {bool sync = true}) {
    state = fps;
    ref.read(sharedPreferencesProvider).setInt(_key, fps);
    if (sync) {
      ref.read(syncServiceProvider).syncSetting('frameRate', fps);
    }
  }
}

final frameRateProvider = NotifierProvider<FrameRateNotifier, int>(() => FrameRateNotifier());

void resetSettingsToDefaults(Ref ref) {
  final prefs = ref.read(sharedPreferencesProvider);
  prefs.remove(ConstellationLabelsNotifier._key);
  prefs.remove(HapticFeedbackNotifier._key);
  prefs.remove(FrameRateNotifier._key);
  
  ref.read(constellationLabelsProvider.notifier).toggle(true, sync: false);
  ref.read(hapticFeedbackProvider.notifier).toggle(true, sync: false);
  ref.read(frameRateProvider.notifier).set(60, sync: false);
}
