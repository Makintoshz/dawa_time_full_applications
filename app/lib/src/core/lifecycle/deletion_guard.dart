class DeletionGuard {
  bool _active = false;

  bool get isActive => _active;

  void begin() => _active = true;

  void end() => _active = false;
}
