import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/pairing/domain/usecases/get_parent_pairing_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockPairingRepository repository;
  late GetParentPairingState useCase;

  setUp(() {
    repository = MockPairingRepository();
    useCase = GetParentPairingState(repository);
  });

  test('a cached id wins without calling the API', () async {
    when(() => repository.readPairedProfileId())
        .thenAnswer((_) async => const Ok('01JPROFILE'));

    expect((await useCase(const NoParams())).dataOrNull, '01JPROFILE');
    verifyNever(() => repository.fetchAttachedProfileId());
  });

  test('no cached id asks the API', () async {
    when(() => repository.readPairedProfileId())
        .thenAnswer((_) async => const Ok(null));
    when(() => repository.fetchAttachedProfileId())
        .thenAnswer((_) async => const Ok('01JPROFILE'));

    expect((await useCase(const NoParams())).dataOrNull, '01JPROFILE');
  });

  test('a cache read failure still asks the API', () async {
    when(() => repository.readPairedProfileId())
        .thenAnswer((_) async => const Err(CacheFailure()));
    when(() => repository.fetchAttachedProfileId())
        .thenAnswer((_) async => const Err(NetworkFailure()));

    expect(
      (await useCase(const NoParams())).failureOrNull,
      const NetworkFailure(),
    );
  });
}
