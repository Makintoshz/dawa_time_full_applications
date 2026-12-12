import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:app/src/features/parents/presentation/bloc/parents_list_bloc.dart';
import 'package:app/src/features/sync/domain/entities/profile_deleted_signal.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockGetLinkedParents getLinkedParents;
  late StreamController<DoseMissedSignal> signals;
  late StreamController<ProfileDeletedSignal> deletions;

  setUpAll(registerFallbacks);

  setUp(() {
    getLinkedParents = MockGetLinkedParents();
    signals = StreamController<DoseMissedSignal>.broadcast();
    deletions = StreamController<ProfileDeletedSignal>.broadcast();
    when(() => getLinkedParents(any()))
        .thenAnswer((_) async => const Ok([tParentA, tParentB]));
  });

  tearDown(() async {
    await signals.close();
    await deletions.close();
  });

  ParentsListBloc build() => ParentsListBloc(
    getLinkedParents: getLinkedParents,
    unlinkParent: MockUnlinkParent(),
    doseMissed: signals.stream,
    profileDeleted: deletions.stream,
  );

  blocTest<ParentsListBloc, ParentsListState>(
    'one dose_missed = one reload, keeping the list while loading',
    build: build,
    seed: () => const ParentsListLoaded([tParentA]),
    act: (bloc) async {
      signals.add(const DoseMissedSignal(profileId: 'x'));
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => const [
      ParentsListLoaded([tParentA, tParentB]),
    ],
    verify: (_) => verify(() => getLinkedParents(any())).called(1),
  );

  blocTest<ParentsListBloc, ParentsListState>(
    'one profile_deleted = one reload; the deleted parent drops out',
    build: build,
    seed: () => const ParentsListLoaded([tParentA, tParentB]),
    act: (bloc) async {
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Ok([tParentA]));
      deletions.add(ProfileDeletedSignal(tParentB.id));
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => const [
      ParentsListLoaded([tParentA]),
    ],
    verify: (_) => verify(() => getLinkedParents(any())).called(1),
  );

  blocTest<ParentsListBloc, ParentsListState>(
    'a failed refresh keeps the shown list',
    build: build,
    seed: () => const ParentsListLoaded([tParentA]),
    act: (bloc) {
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      bloc.add(const ParentsListRefreshed());
    },
    expect: () => const <ParentsListState>[],
  );

  blocTest<ParentsListBloc, ParentsListState>(
    'a failed first load still shows the failure',
    build: build,
    act: (bloc) {
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Err(ServerFailure()));
      bloc.add(const ParentsListRefreshed());
    },
    expect: () => const [ParentsListLoading(), ParentsListFailed()],
  );

  test(
    'close cancels the dose_missed and profile_deleted subscriptions',
    () async {
      final bloc = build();
      expect(signals.hasListener, isTrue);
      expect(deletions.hasListener, isTrue);
      await bloc.close();
      expect(signals.hasListener, isFalse);
      expect(deletions.hasListener, isFalse);
    },
  );
}
