import '../entities/dose_missed_signal.dart';

typedef MissedDoseTapHandler = void Function(String profileId);

abstract interface class MissedDoseNotifications {
  Future<void> initialize({MissedDoseTapHandler? onTap});

  Future<void> show(DoseMissedSignal signal);

  Future<String?> launchProfileId();

  Future<void> cancelAll();
}
