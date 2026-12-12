import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses type, profile_id and event_id only', () {
    expect(
      DoseMissedSignal.tryParse({
        'type': 'dose_missed',
        'profile_id': '01P',
        'event_id': '01E',
      }),
      const DoseMissedSignal(profileId: '01P', eventId: '01E'),
    );
    expect(
      DoseMissedSignal.tryParse({'type': 'dose_missed', 'profile_id': '01P'}),
      const DoseMissedSignal(profileId: '01P'),
    );
  });

  test('anything else is null', () {
    expect(
      DoseMissedSignal.tryParse({
        'type': 'sync',
        'profile_id': '01P',
        'v': '3',
      }),
      isNull,
    );
    expect(DoseMissedSignal.tryParse({'type': 'dose_missed'}), isNull);
    expect(
      DoseMissedSignal.tryParse({'type': 'dose_missed', 'profile_id': ''}),
      isNull,
    );
    expect(
      DoseMissedSignal.tryParse({'type': 'dose_missed', 'profile_id': 5}),
      isNull,
    );
    expect(DoseMissedSignal.tryParse({}), isNull);
  });

  test('the notification id is stable per slot and 31-bit', () {
    const a = DoseMissedSignal(profileId: '01P', eventId: '01E');
    expect(
      a.notificationId,
      const DoseMissedSignal(profileId: '01P', eventId: '01E').notificationId,
    );
    expect(a.notificationId, inInclusiveRange(0, 0x7fffffff));
  });
}
