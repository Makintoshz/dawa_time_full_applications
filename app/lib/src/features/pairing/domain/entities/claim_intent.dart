enum ClaimIntent {
  join('join'),

  newParent('new_parent'),

  replaceDevice('replace_device');

  const ClaimIntent(this.wireName);

  final String wireName;
}
