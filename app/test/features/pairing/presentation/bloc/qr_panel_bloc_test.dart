import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/pairing/domain/entities/pairing_code.dart';
import 'package:app/src/features/pairing/domain/entities/pairing_code_status.dart';
import 'package:app/src/features/pairing/presentation/bloc/qr_panel_bloc.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockIssuePairingCode issue;
  late MockCheckPairingCode check;

  setUpAll(registerFallbacks);

  setUp(() {
    issue = MockIssuePairingCode();
    check = MockCheckPairingCode();
    when(() => check(any()))
        .thenAnswer((_) async => const Ok(PairingCodeStatus(consumed: false)));
  });

  final start = DateTime.utc(2026, 12, 6, 10);

  QrPanelBloc build(
    FakeAsync async,
    List<QrPanelState> states, {
    DateTime? at,
  }) {
    final clock = async.getClock(at ?? start);
    final bloc = QrPanelBloc(issue: issue, check: check, now: clock.now);
    bloc.stream.listen(states.add);
    bloc.add(const QrPanelStarted());
    async.flushMicrotasks();
    return bloc;
  }

  test(
    'shows the issued code with a 4:30 countdown that ticks every second',
    () {
      fakeAsync((async) {
        when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
        final states = <QrPanelState>[];
        final bloc = build(async, states);

        expect(
          bloc.state,
          QrPanelShowing(
            code: tPairingCode,
            refreshIn: const Duration(minutes: 4, seconds: 30),
          ),
        );
        async.elapse(const Duration(seconds: 1));
        expect(
          bloc.state,
          QrPanelShowing(
            code: tPairingCode,
            refreshIn: const Duration(minutes: 4, seconds: 29),
          ),
        );

        bloc.close();
        async.flushMicrotasks();
      });
    },
  );

  test('fetches a new code at 4:30', () {
    fakeAsync((async) {
      var calls = 0;
      when(() => issue(any())).thenAnswer(
        (_) async => Ok(calls++ == 0 ? tPairingCode : tPairingCode2),
      );
      final bloc = build(async, []);

      async.elapse(const Duration(minutes: 4, seconds: 29));
      expect((bloc.state as QrPanelShowing).code, tPairingCode);
      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();

      expect(calls, 2);
      expect(
        bloc.state,
        QrPanelShowing(
          code: tPairingCode2,
          refreshIn: const Duration(minutes: 4, seconds: 30),
        ),
      );

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('a claim seen by the poll after 4 s emits claimed by 6 s', () {
    fakeAsync((async) {
      when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
      when(() => check(tPairingCode.id)).thenAnswer(
        (_) async => async.elapsed >= const Duration(seconds: 4)
            ? const Ok(
                PairingCodeStatus(consumed: true, profileId: '01JPROFILE'),
              )
            : const Ok(PairingCodeStatus(consumed: false)),
      );
      final states = <QrPanelState>[];
      final bloc = build(async, states);

      async.elapse(const Duration(seconds: 5));
      expect(bloc.state, isA<QrPanelShowing>());
      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();

      expect(bloc.state, const QrPanelClaimed('01JPROFILE'));
      clearInteractions(check);
      async.elapse(const Duration(seconds: 30));
      verifyNever(() => check(any()));
      expect(async.periodicTimerCount, 0);

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('poll errors are ignored until the next poll', () {
    fakeAsync((async) {
      when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
      var polls = 0;
      when(() => check(any())).thenAnswer(
        (_) async => polls++ == 0
            ? const Err(NetworkFailure())
            : const Ok(
                PairingCodeStatus(consumed: true, profileId: '01JPROFILE'),
              ),
      );
      final bloc = build(async, []);

      async.elapse(const Duration(seconds: 3));
      expect(bloc.state, isA<QrPanelShowing>());
      async.elapse(const Duration(seconds: 3));
      expect(bloc.state, const QrPanelClaimed('01JPROFILE'));

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('a code claimed just before the refresh is not lost', () {
    fakeAsync((async) {
      when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
      final bloc = build(async, []);
      async.elapse(const Duration(minutes: 4, seconds: 29));
      when(() => check(tPairingCode.id)).thenAnswer(
        (_) async => const Ok(
          PairingCodeStatus(consumed: true, profileId: '01JPROFILE'),
        ),
      );

      async.elapse(const Duration(seconds: 1));

      expect(bloc.state, const QrPanelClaimed('01JPROFILE'));
      verify(() => issue(any())).called(1);

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('a 401 on issue marks the failure as revoked', () {
    fakeAsync((async) {
      when(() => issue(any()))
          .thenAnswer((_) async => const Err(AuthFailure()));
      final bloc = build(async, []);
      expect(bloc.state, const QrPanelFailed(revoked: true));

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('a failed issue shows the failure; retry issues again', () {
    fakeAsync((async) {
      when(() => issue(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      final bloc = build(async, []);
      expect(bloc.state, const QrPanelFailed());
      expect(async.periodicTimerCount, 0);

      when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
      bloc.add(const QrPanelRetried());
      async.flushMicrotasks();
      expect(bloc.state, isA<QrPanelShowing>());

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('close cancels every timer', () {
    fakeAsync((async) {
      when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
      final bloc = build(async, []);
      expect(async.periodicTimerCount, 2);

      bloc.close();
      async.flushMicrotasks();

      expect(async.periodicTimerCount, 0);
    });
  });

  test('the countdown follows expires_at when the code has less than 5 minutes left', () {
    fakeAsync((async) {
      when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
      final bloc = build(async, [], at: DateTime.utc(2026, 12, 6, 10, 2));

      expect(
        bloc.state,
        QrPanelShowing(
          code: tPairingCode,
          refreshIn: const Duration(minutes: 2, seconds: 30),
        ),
      );

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test(
    'a code that already looks expired (device clock off) falls back to 4:30',
    () {
      fakeAsync((async) {
        when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
        final bloc = build(async, [], at: DateTime.utc(2026, 12, 6, 11));

        expect(
          bloc.state,
          QrPanelShowing(
            code: tPairingCode,
            refreshIn: QrPanelBloc.refreshAfter,
          ),
        );

        bloc.close();
        async.flushMicrotasks();
      });
    },
  );

  test('the old QR is hidden while its replacement loads', () {
    fakeAsync((async) {
      final next = Completer<Result<PairingCode>>();
      var calls = 0;
      when(() => issue(any())).thenAnswer(
        (_) => calls++ == 0 ? Future.value(Ok(tPairingCode)) : next.future,
      );
      final bloc = build(async, []);

      async.elapse(QrPanelBloc.refreshAfter);
      expect(bloc.state, const QrPanelLoading());

      next.complete(Ok(tPairingCode2));
      async.flushMicrotasks();
      expect((bloc.state as QrPanelShowing).code, tPairingCode2);

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('paused: no polling and no countdown until resumed', () {
    fakeAsync((async) {
      when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
      final bloc = build(async, []);
      bloc.add(const QrPanelPaused());
      async.flushMicrotasks();
      clearInteractions(check);

      expect(async.periodicTimerCount, 0);
      async.elapse(const Duration(minutes: 1));
      verifyNever(() => check(any()));

      bloc.add(const QrPanelResumed());
      async.flushMicrotasks();
      verify(() => check(tPairingCode.id)).called(1);
      expect(
        bloc.state,
        QrPanelShowing(
          code: tPairingCode,
          refreshIn: const Duration(minutes: 3, seconds: 30),
        ),
      );
      expect(async.periodicTimerCount, 2);

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('resumed after the code expired: a new code is issued at once', () {
    fakeAsync((async) {
      var calls = 0;
      when(() => issue(any())).thenAnswer(
        (_) async => Ok(calls++ == 0 ? tPairingCode : tPairingCode2),
      );
      final states = <QrPanelState>[];
      final bloc = build(async, states);
      bloc.add(const QrPanelPaused());
      async.flushMicrotasks();

      async.elapse(const Duration(minutes: 10));
      expect(calls, 1);
      expect((bloc.state as QrPanelShowing).code, tPairingCode);

      bloc.add(const QrPanelResumed());
      async.flushMicrotasks();

      expect(calls, 2);
      expect(states, contains(const QrPanelLoading()));
      expect(
        bloc.state,
        QrPanelShowing(
          code: tPairingCode2,
          refreshIn: QrPanelBloc.refreshAfter,
        ),
      );
      expect(async.periodicTimerCount, 2);

      bloc.close();
      async.flushMicrotasks();
    });
  });

  test(
    'resumed after expiry: a claim made while away is reported, not replaced',
    () {
      fakeAsync((async) {
        when(() => issue(any())).thenAnswer((_) async => Ok(tPairingCode));
        final bloc = build(async, []);
        bloc.add(const QrPanelPaused());
        async.flushMicrotasks();
        when(() => check(tPairingCode.id)).thenAnswer(
          (_) async => const Ok(
            PairingCodeStatus(consumed: true, profileId: '01JPROFILE'),
          ),
        );

        async.elapse(const Duration(minutes: 10));
        bloc.add(const QrPanelResumed());
        async.flushMicrotasks();

        expect(bloc.state, const QrPanelClaimed('01JPROFILE'));
        verify(() => issue(any())).called(1);

        bloc.close();
        async.flushMicrotasks();
      });
    },
  );
}
