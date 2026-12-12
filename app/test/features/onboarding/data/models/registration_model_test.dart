import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/features/onboarding/data/models/registration_model.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/domain/entities/device_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the 201 body', () {
    final model = RegistrationModel.fromJson({
      'device': {'id': '01J', 'role': 'parent'},
      'token': '1|abc',
    });
    expect(model.token, '1|abc');
    expect(
      model.toEntity(),
      const DeviceSession(deviceId: '01J', role: DeviceRole.parent),
    );
  });

  test('rejects unexpected bodies', () {
    expect(
      () => RegistrationModel.fromJson({
        'device': {'id': '01J', 'role': 'admin'},
        'token': 't',
      }),
      throwsA(isA<ParsingException>()),
    );
    expect(
      () => RegistrationModel.fromJson({
        'device': {'id': '01J', 'role': 'parent'},
      }),
      throwsA(isA<ParsingException>()),
    );
    expect(
      () => RegistrationModel.fromJson('nope'),
      throwsA(isA<ParsingException>()),
    );
  });
}
