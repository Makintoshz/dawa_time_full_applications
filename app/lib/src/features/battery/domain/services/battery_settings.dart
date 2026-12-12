import '../entities/phone_maker.dart';

abstract interface class BatterySettings {
  Future<bool> isExempt();

  Future<void> requestExemption();

  Future<void> openAppSettings();

  Future<PhoneMaker?> maker();
}
