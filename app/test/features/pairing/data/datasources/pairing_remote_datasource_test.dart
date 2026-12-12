import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/features/pairing/data/datasources/pairing_remote_datasource.dart';
import 'package:app/src/features/pairing/domain/entities/claim_intent.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_dio.dart';

void main() {
  final code = 'a' * 43;

  test('issueCode posts to /pairing/codes and parses the code', () async {
    final fake = fakeDio(201, {
      'id': '01JCODE',
      'code': code,
      'short_code': '04827316',
      'expires_at': '2026-12-06T10:05:00Z',
    });

    final model = await PairingRemoteDataSourceImpl(fake.dio).issueCode();

    expect(fake.adapter.lastRequest!.method, 'POST');
    expect(fake.adapter.lastRequest!.path, '/pairing/codes');
    expect(model.id, '01JCODE');
    expect(model.code, code);
    expect(model.shortCode, '04827316');
    expect(model.expiresAt, DateTime.utc(2026, 12, 6, 10, 5));
    expect(model.toEntity().qrData, 'dawatime:pair:$code');
  });

  test('checkCode reads consumed and the profile id', () async {
    final fake = fakeDio(200, {
      'id': '01JCODE',
      'consumed': true,
      'parent_profile_id': '01JPROFILE',
    });

    final model = await PairingRemoteDataSourceImpl(fake.dio)
        .checkCode('01JCODE');

    expect(fake.adapter.lastRequest!.method, 'GET');
    expect(fake.adapter.lastRequest!.path, '/pairing/codes/01JCODE');
    expect(model.consumed, isTrue);
    expect(model.profileId, '01JPROFILE');
  });

  test('inspectCode posts the code and returns attached', () async {
    final fake = fakeDio(200, {'attached': true});

    expect(
      await PairingRemoteDataSourceImpl(fake.dio).inspectCode(code),
      isTrue,
    );
    expect(fake.adapter.lastRequest!.path, '/pairing/inspect');
    expect(fake.adapter.lastRequest!.data, {'code': code});
  });

  test('claimCode sends intent and name; join sends no name', () async {
    var fake = fakeDio(200, {
      'parent_profile': {'id': '01JPROFILE', 'display_name': 'الوالدة'},
    });
    final profile = await PairingRemoteDataSourceImpl(fake.dio).claimCode(
      code: code,
      intent: ClaimIntent.newParent,
      displayName: 'الوالدة',
    );
    expect(fake.adapter.lastRequest!.path, '/pairing/claim');
    expect(fake.adapter.lastRequest!.data, {
      'code': code,
      'intent': 'new_parent',
      'display_name': 'الوالدة',
    });
    expect(profile.toEntity().displayName, 'الوالدة');

    fake = fakeDio(200, {
      'parent_profile': {'id': '01JPROFILE', 'display_name': 'الوالدة'},
    });
    await PairingRemoteDataSourceImpl(fake.dio)
        .claimCode(code: code, intent: ClaimIntent.join);
    expect(fake.adapter.lastRequest!.data, {'code': code, 'intent': 'join'});
  });

  test('fetchAttachedProfileId reads devices/me', () async {
    var fake = fakeDio(200, {
      'device': {
        'id': '01JDEV',
        'role': 'parent',
        'parent_profile_id': '01JPROFILE',
      },
    });
    expect(
      await PairingRemoteDataSourceImpl(fake.dio).fetchAttachedProfileId(),
      '01JPROFILE',
    );
    expect(fake.adapter.lastRequest!.path, '/devices/me');

    fake = fakeDio(200, {
      'device': {'id': '01JDEV', 'role': 'parent', 'parent_profile_id': null},
    });
    expect(
      await PairingRemoteDataSourceImpl(fake.dio).fetchAttachedProfileId(),
      isNull,
    );
  });

  test('410 and 409 become ServerException with the API code', () async {
    var fake = fakeDio(410, {
      'error': {'code': 'pairing_code_invalid', 'message': 'x'},
    });
    await expectLater(
      PairingRemoteDataSourceImpl(fake.dio).inspectCode(code),
      throwsA(
        isA<ServerException>().having(
          (e) => e.code,
          'code',
          'pairing_code_invalid',
        ),
      ),
    );

    fake = fakeDio(409, {
      'error': {'code': 'pairing_intent_mismatch', 'message': 'x'},
    });
    await expectLater(
      PairingRemoteDataSourceImpl(fake.dio)
          .claimCode(code: code, intent: ClaimIntent.join),
      throwsA(
        isA<ServerException>().having(
          (e) => e.code,
          'code',
          'pairing_intent_mismatch',
        ),
      ),
    );
  });

  test('a malformed body is a parsing error', () async {
    final fake = fakeDio(201, {'id': '01JCODE'});
    await expectLater(
      PairingRemoteDataSourceImpl(fake.dio).issueCode(),
      throwsA(isA<ParsingException>()),
    );
  });

  test(
    'claimCode replace_device sends the parent profile id and no name',
    () async {
      final fake = fakeDio(200, {
        'parent_profile': {'id': '01JPROFILE', 'display_name': 'الوالدة'},
      });
      final profile = await PairingRemoteDataSourceImpl(fake.dio).claimCode(
        code: code,
        intent: ClaimIntent.replaceDevice,
        parentProfileId: '01JPROFILE',
      );
      expect(fake.adapter.lastRequest!.path, '/pairing/claim');
      expect(fake.adapter.lastRequest!.data, {
        'code': code,
        'intent': 'replace_device',
        'parent_profile_id': '01JPROFILE',
      });
      expect(profile.toEntity().id, '01JPROFILE');
    },
  );

  test(
    'fetchAttachedProfileId: a revoked token is an UnauthorizedException',
    () async {
      final fake = fakeDio(401, {
        'error': {'code': 'unauthenticated', 'message': 'x'},
      });
      await expectLater(
        PairingRemoteDataSourceImpl(fake.dio).fetchAttachedProfileId(),
        throwsA(isA<UnauthorizedException>()),
      );
    },
  );
}
