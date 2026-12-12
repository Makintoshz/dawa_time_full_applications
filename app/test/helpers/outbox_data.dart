import 'package:app/src/features/alarms/data/datasources/alarm_local_datasource.dart';

List<LocalConfirmation> confirmations(int count, {String medicineId = 'm1'}) =>
    [
      for (var i = 0; i < count; i++)
        (
          medicineId: medicineId,
          scheduledAt: DateTime.utc(2026, 12, 5).add(Duration(minutes: i * 30)),
          takenAt: DateTime.utc(2026, 12, 5).add(Duration(minutes: i * 30 + 2)),
          keepUntil: DateTime.utc(2026, 12, 9),
        ),
    ];
