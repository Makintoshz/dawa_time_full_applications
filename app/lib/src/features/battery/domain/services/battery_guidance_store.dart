abstract interface class BatteryGuidanceStore {
  Future<bool> isDone();

  Future<void> markDone();
}
