import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/services/battery_guidance_store.dart';

final class PrefsBatteryGuidanceStore implements BatteryGuidanceStore {
  const PrefsBatteryGuidanceStore(this._prefs);

  static const String key = 'battery_guidance_done';

  final SharedPreferences _prefs;

  @override
  Future<bool> isDone() async => _prefs.getBool(key) ?? false;

  @override
  Future<void> markDone() async {
    if (!await _prefs.setBool(key, true)) {
      throw StateError('battery guidance flag not stored');
    }
  }
}
