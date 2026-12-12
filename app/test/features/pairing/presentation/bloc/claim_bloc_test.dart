import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/pairing/domain/entities/claim_intent.dart';
import 'package:app/src/features/pairing/domain/entities/parent_name.dart';
import 'package:app/src/features/pairing/domain/usecases/claim_pairing_code.dart';
import 'package:app/src/features/pairing/presentation/bloc/claim_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockInspectPairingCode inspect;
  late MockClaimPairingCode claim;
  late MockGetLinkedParents getLinkedParents;

  final code = 'c' * 43;
  final qr = 'dawatime:pair:$code';

  setUpAll(registerFallbacks);

  setUp(() {
    inspect = MockInspectPairingCode();
    claim = MockClaimPairingCode();
    getLinkedParents = MockGetLinkedParents();
  });

  ClaimBloc build() => ClaimBloc(
    inspect: inspect,
    claim: claim,
    getLinkedParents: getLinkedParents,
  );

  blocTest<ClaimBloc, ClaimState>(
    'a foreign QR shows not-our-code and makes no API call',
    build: build,
    act: (bloc) => bloc
      ..add(const CodeScanned('https://example.com'))
      ..add(const CodeScanned('dawatime:pair:')),
    expect: () => const [ClaimScanning(notOurCode: true)],
    verify: (_) => verifyNever(() => inspect(any())),
  );

  blocTest<ClaimBloc, ClaimState>(
    'attached parent device: joins at once, no choice',
    setUp: () {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(true));
      when(() => claim(any())).thenAnswer((_) async => const Ok(tParentA));
    },
    build: build,
    act: (bloc) => bloc.add(CodeScanned(qr)),
    expect: () => const [
      ClaimChecking(),
      ClaimClaiming(),
      ClaimSucceeded(tParentA),
    ],
    verify: (_) {
      verify(() => claim(ClaimParams(code: code, intent: ClaimIntent.join)))
          .called(1);
      verifyNever(() => getLinkedParents(any()));
    },
  );

  blocTest<ClaimBloc, ClaimState>(
    'typed 8 digits: the same inspect and claim as a scan',
    setUp: () {
      when(() => inspect('04827316')).thenAnswer((_) async => const Ok(true));
      when(() => claim(any())).thenAnswer((_) async => const Ok(tParentA));
    },
    build: build,
    act: (bloc) => bloc.add(const CodeTyped('04827316')),
    expect: () => const [
      ClaimChecking(),
      ClaimClaiming(),
      ClaimSucceeded(tParentA),
    ],
    verify: (_) => verify(
      () =>
          claim(const ClaimParams(code: '04827316', intent: ClaimIntent.join)),
    ).called(1),
  );

  blocTest<ClaimBloc, ClaimState>(
    'typing works when the camera is denied too',
    setUp: () {
      when(() => inspect('04827316')).thenAnswer((_) async => const Ok(true));
      when(() => claim(any())).thenAnswer((_) async => const Ok(tParentA));
    },
    build: build,
    seed: () => const ClaimCameraDenied(),
    act: (bloc) => bloc.add(const CodeTyped('04827316')),
    verify: (_) => verify(() => inspect('04827316')).called(1),
  );

  blocTest<ClaimBloc, ClaimState>(
    'typed digits that are not 8: invalid code, no API call',
    build: build,
    act: (bloc) => bloc.add(const CodeTyped('1234')),
    expect: () => const [ClaimFailed(ClaimFailureReason.invalidCode)],
    verify: (_) => verifyNever(() => inspect(any())),
  );

  blocTest<ClaimBloc, ClaimState>(
    'a burst of detections sends one inspect',
    setUp: () {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(true));
      when(() => claim(any())).thenAnswer((_) async => const Ok(tParentA));
    },
    build: build,
    act: (bloc) => bloc
      ..add(CodeScanned(qr))
      ..add(CodeScanned(qr))
      ..add(CodeScanned(qr)),
    verify: (_) => verify(() => inspect(code)).called(1),
  );

  blocTest<ClaimBloc, ClaimState>(
    'unattached with no linked parents: choice with «والد جديد» only',
    setUp: () {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any())).thenAnswer((_) async => const Ok([]));
    },
    build: build,
    act: (bloc) => bloc.add(CodeScanned(qr)),
    expect: () => const [ClaimChecking(), ClaimChoice([])],
  );

  blocTest<ClaimBloc, ClaimState>(
    'unattached with two linked parents: both listed',
    setUp: () {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Ok([tParentA, tParentB]));
    },
    build: build,
    act: (bloc) => bloc.add(CodeScanned(qr)),
    expect: () => const [
      ClaimChecking(),
      ClaimChoice([tParentA, tParentB]),
    ],
  );

  blocTest<ClaimBloc, ClaimState>(
    'new parent: an empty or 51-character name is blocked without an API call',
    setUp: () {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any())).thenAnswer((_) async => const Ok([]));
    },
    build: build,
    act: (bloc) async {
      bloc.add(CodeScanned(qr));
      await Future<void>.delayed(Duration.zero);
      bloc
        ..add(const NewParentChosen())
        ..add(const ParentNameSubmitted('   '))
        ..add(ParentNameSubmitted('ب' * 51));
    },
    expect: () => const [
      ClaimChecking(),
      ClaimChoice([]),
      ClaimNaming(),
      ClaimNaming(error: ParentNameError.required),
      ClaimNaming(error: ParentNameError.tooLong),
    ],
    verify: (_) => verifyNever(() => claim(any())),
  );

  blocTest<ClaimBloc, ClaimState>(
    'new parent: a valid name claims with new_parent and the trimmed name',
    setUp: () {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any())).thenAnswer((_) async => const Ok([]));
      when(() => claim(any())).thenAnswer((_) async => const Ok(tParentA));
    },
    build: build,
    act: (bloc) async {
      bloc.add(CodeScanned(qr));
      await Future<void>.delayed(Duration.zero);
      bloc
        ..add(const NewParentChosen())
        ..add(ParentNameSubmitted(' ${'ب' * 50} '));
    },
    skip: 3,
    expect: () => const [ClaimClaiming(), ClaimSucceeded(tParentA)],
    verify: (_) => verify(
      () => claim(
        ClaimParams(
          code: code,
          intent: ClaimIntent.newParent,
          displayName: 'ب' * 50,
        ),
      ),
    ).called(1),
  );

  blocTest<ClaimBloc, ClaimState>(
    'an expired code shows the invalid-code failure; retry returns to scanning',
    setUp: () =>
        when(() => inspect(code))
            .thenAnswer((_) async => const Err(PairingCodeInvalidFailure())),
    build: build,
    act: (bloc) async {
      bloc.add(CodeScanned(qr));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const ClaimRetried());
    },
    expect: () => const [
      ClaimChecking(),
      ClaimFailed(ClaimFailureReason.invalidCode),
      ClaimScanning(),
    ],
  );

  blocTest<ClaimBloc, ClaimState>(
    'a dawatime:pair: value with a malformed code shows the invalid-code failure without an API call',
    build: build,
    act: (bloc) => bloc.add(const CodeScanned('dawatime:pair:short!')),
    expect: () => const [ClaimFailed(ClaimFailureReason.invalidCode)],
    verify: (_) => verifyNever(() => inspect(any())),
  );

  blocTest<ClaimBloc, ClaimState>(
    'a 422 from inspect shows the invalid-code failure',
    setUp: () =>
        when(() => inspect(code))
            .thenAnswer((_) async => const Err(ValidationFailure())),
    build: build,
    act: (bloc) => bloc.add(CodeScanned(qr)),
    expect: () => const [
      ClaimChecking(),
      ClaimFailed(ClaimFailureReason.invalidCode),
    ],
  );

  blocTest<ClaimBloc, ClaimState>(
    'a 422 from claim shows the invalid-code failure',
    setUp: () {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(true));
      when(() => claim(any()))
          .thenAnswer((_) async => const Err(ValidationFailure()));
    },
    build: build,
    act: (bloc) => bloc.add(CodeScanned(qr)),
    expect: () => const [
      ClaimChecking(),
      ClaimClaiming(),
      ClaimFailed(ClaimFailureReason.invalidCode),
    ],
  );

  for (final failure in const [
    NetworkFailure(),
    ServerFailure(code: 'server_error'),
    ServerFailure(code: 'pairing_intent_mismatch'),
  ]) {
    blocTest<ClaimBloc, ClaimState>(
      'claim failure $failure is a neutral retry',
      setUp: () {
        when(() => inspect(code)).thenAnswer((_) async => const Ok(true));
        when(() => claim(any())).thenAnswer((_) async => Err(failure));
      },
      build: build,
      act: (bloc) => bloc.add(CodeScanned(qr)),
      expect: () => const [
        ClaimChecking(),
        ClaimClaiming(),
        ClaimFailed(ClaimFailureReason.retryable),
      ],
    );
  }

  blocTest<ClaimBloc, ClaimState>(
    'camera denied',
    build: build,
    act: (bloc) => bloc.add(const CameraDenied()),
    expect: () => const [ClaimCameraDenied()],
  );

  group('replace device', () {
    void unattachedWithParents() {
      when(() => inspect(code)).thenAnswer((_) async => const Ok(false));
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Ok([tParentA, tParentB]));
    }

    blocTest<ClaimBloc, ClaimState>(
      'claims replace_device with the chosen parent id',
      setUp: () {
        unattachedWithParents();
        when(() => claim(any())).thenAnswer((_) async => const Ok(tParentB));
      },
      build: build,
      act: (bloc) async {
        bloc.add(CodeScanned(qr));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const ReplaceDeviceChosen(tParentB));
      },
      expect: () => const [
        ClaimChecking(),
        ClaimChoice([tParentA, tParentB]),
        ClaimClaiming(),
        ClaimSucceeded(tParentB),
      ],
      verify: (_) => verify(
        () => claim(
          ClaimParams(
            code: code,
            intent: ClaimIntent.replaceDevice,
            parentProfileId: tParentB.id,
          ),
        ),
      ).called(1),
    );

    for (final (failure, reason) in [
      (const NotFoundFailure() as Failure, ClaimFailureReason.retryable),
      (
        const ServerFailure(code: 'pairing_intent_mismatch'),
        ClaimFailureReason.retryable,
      ),
      (const NetworkFailure(), ClaimFailureReason.retryable),
      (const PairingCodeInvalidFailure(), ClaimFailureReason.invalidCode),
    ]) {
      blocTest<ClaimBloc, ClaimState>(
        '$failure maps to $reason',
        setUp: () {
          unattachedWithParents();
          when(() => claim(any())).thenAnswer((_) async => Err(failure));
        },
        build: build,
        act: (bloc) async {
          bloc.add(CodeScanned(qr));
          await Future<void>.delayed(Duration.zero);
          bloc.add(const ReplaceDeviceChosen(tParentA));
        },
        skip: 2,
        expect: () => [const ClaimClaiming(), ClaimFailed(reason)],
      );
    }

    blocTest<ClaimBloc, ClaimState>(
      'ignored outside the choice',
      build: build,
      act: (bloc) => bloc.add(const ReplaceDeviceChosen(tParentA)),
      expect: () => const <ClaimState>[],
      verify: (_) => verifyNever(() => claim(any())),
    );
  });
}
