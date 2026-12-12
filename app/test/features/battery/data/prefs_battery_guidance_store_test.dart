import 'package:app/src/features/battery/data/services/prefs_battery_guidance_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('unset → not done; markDone stores battery_guidance_done', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = PrefsBatteryGuidanceStore(prefs);

    expect(await store.isDone(), isFalse);
    await store.markDone();
    expect(await store.isDone(), isTrue);
    expect(prefs.getBool('battery_guidance_done'), isTrue);
  });

  test('a stored flag reads done', () async {
    SharedPreferences.setMockInitialValues({'battery_guidance_done': true});
    expect(
      await PrefsBatteryGuidanceStore(await SharedPreferences.getInstance())
          .isDone(),
      isTrue,
    );
  });
}
