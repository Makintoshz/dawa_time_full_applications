enum DoseStatus {
  pending('pending'),
  taken('taken'),
  missed('missed'),
  takenLate('taken_late');

  const DoseStatus(this.apiValue);

  final String apiValue;

  static DoseStatus? tryParse(Object? value) {
    for (final status in values) {
      if (status.apiValue == value) return status;
    }
    return null;
  }
}
