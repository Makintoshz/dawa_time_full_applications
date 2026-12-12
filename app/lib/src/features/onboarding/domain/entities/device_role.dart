enum DeviceRole {
  parent('parent'),
  follower('follower');

  const DeviceRole(this.wireName);

  final String wireName;

  static DeviceRole? fromWireName(String? value) {
    for (final role in values) {
      if (role.wireName == value) return role;
    }
    return null;
  }
}
