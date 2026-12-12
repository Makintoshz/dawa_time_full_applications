import 'package:app/src/features/battery/domain/entities/phone_maker.dart';
import 'package:app/src/features/battery/domain/services/battery_guidance_store.dart';
import 'package:app/src/features/battery/domain/services/battery_settings.dart';

class FakeBatterySettings implements BatterySettings {
  FakeBatterySettings({
    this.exempt = false,
    this.phoneMaker,
    this.grantOnRequest = false,
  });

  bool exempt;
  PhoneMaker? phoneMaker;

  bool grantOnRequest;
  int exemptionRequests = 0;
  int appSettingsOpens = 0;
  int exemptChecks = 0;

  @override
  Future<bool> isExempt() async {
    exemptChecks++;
    return exempt;
  }

  @override
  Future<void> requestExemption() async {
    exemptionRequests++;
    if (grantOnRequest) exempt = true;
  }

  @override
  Future<void> openAppSettings() async => appSettingsOpens++;

  @override
  Future<PhoneMaker?> maker() async => phoneMaker;
}

class FakeBatteryGuidanceStore implements BatteryGuidanceStore {
  FakeBatteryGuidanceStore({this.done = false});

  bool done;
  Object? readError;
  Object? writeError;
  int writes = 0;

  @override
  Future<bool> isDone() async {
    if (readError != null) throw readError!;
    return done;
  }

  @override
  Future<void> markDone() async {
    writes++;
    if (writeError != null) throw writeError!;
    done = true;
  }
}
