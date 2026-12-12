import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/pairing/domain/entities/parent_profile_summary.dart';
import 'package:app/src/features/parents/presentation/bloc/parents_list_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockGetLinkedParents getLinkedParents;
  late MockUnlinkParent unlinkParent;

  setUpAll(registerFallbacks);

  setUp(() {
    getLinkedParents = MockGetLinkedParents();
    unlinkParent = MockUnlinkParent();
  });

  blocTest<ParentsListBloc, ParentsListState>(
    'loads the parents',
    setUp: () =>
        when(() => getLinkedParents(any()))
            .thenAnswer((_) async => const Ok([tParentA, tParentB])),
    build: () => ParentsListBloc(
      getLinkedParents: getLinkedParents,
      unlinkParent: unlinkParent,
    ),
    act: (bloc) => bloc.add(const ParentsListRequested()),
    expect: () => const [
      ParentsListLoading(),
      ParentsListLoaded([tParentA, tParentB]),
    ],
  );

  blocTest<ParentsListBloc, ParentsListState>(
    'a failed load shows the failure',
    setUp: () =>
        when(() => getLinkedParents(any()))
            .thenAnswer((_) async => const Err(NetworkFailure())),
    build: () => ParentsListBloc(
      getLinkedParents: getLinkedParents,
      unlinkParent: unlinkParent,
    ),
    act: (bloc) => bloc.add(const ParentsListRequested()),
    expect: () => const [ParentsListLoading(), ParentsListFailed()],
  );

  final done = Completer<void>();
  blocTest<ParentsListBloc, ParentsListState>(
    'refresh keeps the list while loading and completes its signal',
    setUp: () =>
        when(() => getLinkedParents(any()))
            .thenAnswer((_) async => const Ok([tParentA, tParentB])),
    build: () => ParentsListBloc(
      getLinkedParents: getLinkedParents,
      unlinkParent: unlinkParent,
    ),
    seed: () => const ParentsListLoaded([tParentA]),
    act: (bloc) => bloc.add(ParentsListRefreshed(done: done)),
    expect: () => const [
      ParentsListLoaded([tParentA, tParentB]),
    ],
    verify: (_) => expect(done.isCompleted, isTrue),
  );

  group('unlink', () {
    blocTest<ParentsListBloc, ParentsListState>(
      'success removes the card',
      setUp: () =>
          when(() => unlinkParent(any()))
              .thenAnswer((_) async => const Ok(null)),
      build: () => ParentsListBloc(
        getLinkedParents: getLinkedParents,
        unlinkParent: unlinkParent,
      ),
      seed: () => const ParentsListLoaded([tParentA, tParentB]),
      act: (bloc) => bloc.add(ParentUnlinkRequested(tParentA.id)),
      expect: () => const [
        ParentsListLoaded([tParentB]),
      ],
      verify: (_) {
        verify(() => unlinkParent(tParentA.id)).called(1);
        verifyNever(() => getLinkedParents(any()));
      },
    );

    blocTest<ParentsListBloc, ParentsListState>(
      '404 counts as removed',
      setUp: () =>
          when(() => unlinkParent(any()))
              .thenAnswer((_) async => const Err(NotFoundFailure())),
      build: () => ParentsListBloc(
        getLinkedParents: getLinkedParents,
        unlinkParent: unlinkParent,
      ),
      seed: () => const ParentsListLoaded([tParentA, tParentB]),
      act: (bloc) => bloc.add(ParentUnlinkRequested(tParentB.id)),
      expect: () => const [
        ParentsListLoaded([tParentA]),
      ],
    );

    blocTest<ParentsListBloc, ParentsListState>(
      'a failure keeps the card and flags it on every repeat',
      setUp: () =>
          when(() => unlinkParent(any()))
              .thenAnswer((_) async => const Err(NetworkFailure())),
      build: () => ParentsListBloc(
        getLinkedParents: getLinkedParents,
        unlinkParent: unlinkParent,
      ),
      seed: () => const ParentsListLoaded([tParentA, tParentB]),
      act: (bloc) => bloc
        ..add(ParentUnlinkRequested(tParentA.id))
        ..add(ParentUnlinkRequested(tParentA.id)),
      expect: () => const [
        ParentsListLoaded([tParentA, tParentB], unlinkFailed: true),
        ParentsListLoaded([tParentA, tParentB]),
        ParentsListLoaded([tParentA, tParentB], unlinkFailed: true),
      ],
    );

    group('overlapping loads', () {
      late List<Completer<Result<List<ParentProfileSummary>>>> gets;

      setUp(() {
        gets = [];
        when(() => getLinkedParents(any())).thenAnswer((_) {
          final get = Completer<Result<List<ParentProfileSummary>>>();
          gets.add(get);
          return get.future;
        });
      });

      blocTest<ParentsListBloc, ParentsListState>(
        'a refresh started before a successful unlink does not bring the card back',
        setUp: () =>
            when(() => unlinkParent(any()))
                .thenAnswer((_) async => const Ok(null)),
        build: () => ParentsListBloc(
          getLinkedParents: getLinkedParents,
          unlinkParent: unlinkParent,
        ),
        act: (bloc) async {
          bloc.add(const ParentsListRequested());
          await pumpEventQueue();
          gets[0].complete(const Ok([tParentA, tParentB]));
          await pumpEventQueue();
          bloc.add(const ParentsListRefreshed());
          await pumpEventQueue();
          bloc.add(ParentUnlinkRequested(tParentA.id));
          await pumpEventQueue();
          gets[1].complete(const Ok([tParentA, tParentB]));
          await pumpEventQueue();
          bloc.add(const ParentsListRefreshed());
          await pumpEventQueue();
          gets[2].complete(const Ok([tParentA, tParentB]));
        },
        expect: () => const [
          ParentsListLoading(),
          ParentsListLoaded([tParentA, tParentB]),
          ParentsListLoaded([tParentB]),
          ParentsListLoaded([tParentA, tParentB]),
        ],
      );

      blocTest<ParentsListBloc, ParentsListState>(
        'a failed unlink during a reload still shows the failure',
        build: () => ParentsListBloc(
          getLinkedParents: getLinkedParents,
          unlinkParent: unlinkParent,
        ),
        act: (bloc) async {
          final delete = Completer<Result<void>>();
          when(() => unlinkParent(any())).thenAnswer((_) => delete.future);
          bloc.add(const ParentsListRequested());
          await pumpEventQueue();
          gets[0].complete(const Ok([tParentA, tParentB]));
          await pumpEventQueue();
          bloc.add(ParentUnlinkRequested(tParentA.id));
          await pumpEventQueue();
          bloc.add(const ParentsListRequested());
          await pumpEventQueue();
          delete.complete(const Err(NetworkFailure()));
          await pumpEventQueue();
          gets[1].complete(const Ok([tParentA, tParentB]));
        },
        expect: () => const [
          ParentsListLoading(),
          ParentsListLoaded([tParentA, tParentB]),
          ParentsListLoading(),
          ParentsListLoaded([tParentA, tParentB]),
          ParentsListLoaded([tParentA, tParentB], unlinkFailed: true),
        ],
      );

      blocTest<ParentsListBloc, ParentsListState>(
        'a successful unlink during a reload keeps the card out of the reloaded list',
        build: () => ParentsListBloc(
          getLinkedParents: getLinkedParents,
          unlinkParent: unlinkParent,
        ),
        act: (bloc) async {
          final delete = Completer<Result<void>>();
          when(() => unlinkParent(any())).thenAnswer((_) => delete.future);
          bloc.add(const ParentsListRequested());
          await pumpEventQueue();
          gets[0].complete(const Ok([tParentA, tParentB]));
          await pumpEventQueue();
          bloc.add(ParentUnlinkRequested(tParentA.id));
          await pumpEventQueue();
          bloc.add(const ParentsListRequested());
          await pumpEventQueue();
          delete.complete(const Ok(null));
          await pumpEventQueue();
          gets[1].complete(const Ok([tParentA, tParentB]));
        },
        expect: () => const [
          ParentsListLoading(),
          ParentsListLoaded([tParentA, tParentB]),
          ParentsListLoading(),
          ParentsListLoaded([tParentB]),
        ],
      );
    });

    blocTest<ParentsListBloc, ParentsListState>(
      'ignored while the list is not loaded',
      build: () => ParentsListBloc(
        getLinkedParents: getLinkedParents,
        unlinkParent: unlinkParent,
      ),
      seed: () => const ParentsListFailed(),
      act: (bloc) => bloc.add(ParentUnlinkRequested(tParentA.id)),
      expect: () => const <ParentsListState>[],
      verify: (_) => verifyNever(() => unlinkParent(any())),
    );
  });
}
