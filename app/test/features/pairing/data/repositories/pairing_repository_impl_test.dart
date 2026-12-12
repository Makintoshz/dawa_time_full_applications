import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/pairing/data/models/pairing_models.dart';
import 'package:app/src/features/pairing/data/repositories/pairing_repository_impl.dart';
import 'package:app/src/features/pairing/domain/entities/claim_intent.dart';
import 'package:app/src/features/pairing/domain/entities/pairing_code_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockPairingRemoteDataSource remote;
  late MockDeviceLocalDataSource local;
  late PairingRepositoryImpl repository;

  setUpAll(registerFallbacks);

  setUp(() {
    remote = MockPairingRemoteDataSource();
    local = MockDeviceLocalDataSource();
    repository = PairingRepositoryImpl(remote: remote, local: local);
    when(() => local.savePairedProfileId(any())).thenAnswer((_) async {});
  });

  test('pairing_code_invalid maps to PairingCodeInvalidFailure', () async {
    when(() => remote.inspectCode(any())).thenThrow(
      const ServerException(code: 'pairing_code_invalid', statusCode: 410),
    );
    when(
      () => remote.claimCode(
        code: any(named: 'code'),
        intent: any(named: 'intent'),
        displayName: any(named: 'displayName'),
      ),
    ).thenThrow(
      const ServerException(code: 'pairing_code_invalid', statusCode: 410),
    );

    expect(
      (await repository.inspectCode('x')).failureOrNull,
      const PairingCodeInvalidFailure(),
    );
    expect(
      (await repository.claimCode(
        code: 'x',
        intent: ClaimIntent.join,
      )).failureOrNull,
      const PairingCodeInvalidFailure(),
    );
  });

  test('other server codes and network errors stay as they are', () async {
    when(
      () => remote.claimCode(
        code: any(named: 'code'),
        intent: any(named: 'intent'),
        displayName: any(named: 'displayName'),
      ),
    ).thenThrow(
      const ServerException(code: 'pairing_intent_mismatch', statusCode: 409),
    );
    when(() => remote.inspectCode(any())).thenThrow(const TimeoutException());

    expect(
      (await repository.claimCode(
        code: 'x',
        intent: ClaimIntent.join,
      )).failureOrNull,
      const ServerFailure(code: 'pairing_intent_mismatch'),
    );
    expect(
      (await repository.inspectCode('x')).failureOrNull,
      const NetworkFailure(),
    );
  });

  test(
    'a consumed status caches the profile id; an unconsumed one does not',
    () async {
      when(
        () => remote.checkCode('c1'),
      ).thenAnswer((_) async => const PairingCodeStatusModel(consumed: false));
      when(() => remote.checkCode('c2')).thenAnswer(
        (_) async => const PairingCodeStatusModel(
          consumed: true,
          profileId: '01JPROFILE',
        ),
      );

      expect(
        (await repository.checkCode('c1')).dataOrNull,
        const PairingCodeStatus(consumed: false),
      );
      verifyNever(() => local.savePairedProfileId(any()));

      expect(
        (await repository.checkCode('c2')).dataOrNull,
        const PairingCodeStatus(consumed: true, profileId: '01JPROFILE'),
      );
      verify(() => local.savePairedProfileId('01JPROFILE')).called(1);
    },
  );

  test('fetchAttachedProfileId caches an attached id', () async {
    when(() => remote.fetchAttachedProfileId())
        .thenAnswer((_) async => '01JPROFILE');

    expect(
      (await repository.fetchAttachedProfileId()).dataOrNull,
      '01JPROFILE',
    );
    verify(() => local.savePairedProfileId('01JPROFILE')).called(1);
  });

  test('a failed cache write does not fail the status', () async {
    when(() => remote.checkCode(any())).thenAnswer(
      (_) async =>
          const PairingCodeStatusModel(consumed: true, profileId: '01JPROFILE'),
    );
    when(() => local.savePairedProfileId(any()))
        .thenThrow(const CacheException());

    expect((await repository.checkCode('c')).isSuccess, isTrue);
  });

  test('readPairedProfileId reads the cache', () async {
    when(() => local.readPairedProfileId())
        .thenAnswer((_) async => '01JPROFILE');
    expect(await repository.readPairedProfileId(), isA<Ok<String?>>());
    expect((await repository.readPairedProfileId()).dataOrNull, '01JPROFILE');
  });

  test(
    'fetchAttachedProfileId clears the cache when the API says unattached',
    () async {
      when(() => remote.fetchAttachedProfileId()).thenAnswer((_) async => null);
      when(() => local.clearPairedProfileId()).thenAnswer((_) async {});

      expect(await repository.fetchAttachedProfileId(), isA<Ok<String?>>());
      verify(() => local.clearPairedProfileId()).called(1);
      verifyNever(() => local.savePairedProfileId(any()));
    },
  );

  test('a failed cache clear does not fail the check', () async {
    when(() => remote.fetchAttachedProfileId()).thenAnswer((_) async => null);
    when(() => local.clearPairedProfileId()).thenThrow(const CacheException());

    expect((await repository.fetchAttachedProfileId()).isSuccess, isTrue);
  });

  test(
    'a revoked token is an AuthFailure and leaves the cache alone',
    () async {
      when(() => remote.fetchAttachedProfileId())
          .thenThrow(const UnauthorizedException());

      expect(
        (await repository.fetchAttachedProfileId()).failureOrNull,
        const AuthFailure(),
      );
      verifyNever(() => local.clearPairedProfileId());
      verifyNever(() => local.savePairedProfileId(any()));
    },
  );

  test('clearPairedProfileId clears the cache', () async {
    when(() => local.clearPairedProfileId()).thenAnswer((_) async {});

    expect((await repository.clearPairedProfileId()).isSuccess, isTrue);
    verify(() => local.clearPairedProfileId()).called(1);
  });

  test('claimCode passes the parent profile id through', () async {
    when(
      () => remote.claimCode(
        code: any(named: 'code'),
        intent: any(named: 'intent'),
        displayName: any(named: 'displayName'),
        parentProfileId: any(named: 'parentProfileId'),
      ),
    ).thenAnswer(
      (_) async => const ParentProfileSummaryModel(
        id: '01JPROFILEA',
        displayName: 'الوالدة',
      ),
    );

    final result = await repository.claimCode(
      code: 'c',
      intent: ClaimIntent.replaceDevice,
      parentProfileId: '01JPROFILEA',
    );

    expect(result.dataOrNull, tParentA);
    verify(
      () => remote.claimCode(
        code: 'c',
        intent: ClaimIntent.replaceDevice,
        parentProfileId: '01JPROFILEA',
      ),
    ).called(1);
  });
}
