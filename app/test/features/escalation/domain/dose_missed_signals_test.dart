import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:app/src/features/escalation/domain/services/dose_missed_signals.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/escalation_fakes.dart';

void main() {
  test('foreground dose_missed messages become signals; others and malformed ones are dropped', () async {
    final source = FakePushMessageSource();
    final received = <DoseMissedSignal>[];
    final sub = DoseMissedSignals(source).stream.listen(received.add);

    source.foreground
      ..add({'type': 'dose_missed', 'profile_id': 'p1', 'event_id': 'e1'})
      ..add({'type': 'sync', 'profile_id': 'p1', 'v': '3'})
      ..add({'type': 'dose_missed'})
      ..add({'type': 'dose_missed', 'profile_id': 'p2'});
    await Future<void>.delayed(Duration.zero);

    expect(received, const [
      DoseMissedSignal(profileId: 'p1', eventId: 'e1'),
      DoseMissedSignal(profileId: 'p2'),
    ]);
    await sub.cancel();
    expect(source.foreground.hasListener, isFalse);
  });
}
