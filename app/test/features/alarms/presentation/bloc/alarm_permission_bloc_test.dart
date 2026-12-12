import 'package:app/src/core/alarm/alarm_permission.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_permission_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/alarm_fakes.dart';

void main() {
  late FakeAlarmPermissionService service;

  setUp(() => service = FakeAlarmPermissionService());

  test(
    'starts checking',
    () => expect(
      permissionBlocFor(service).state,
      const AlarmPermissionChecking(),
    ),
  );

  blocTest<AlarmPermissionBloc, AlarmPermissionState>(
    'all granted → granted',
    build: () => permissionBlocFor(service),
    act: (bloc) => bloc.add(const AlarmPermissionsChecked()),
    expect: () => [const AlarmPermissionGranted()],
  );

  blocTest<AlarmPermissionBloc, AlarmPermissionState>(
    'notification granted, exact alarm denied → missing [exactAlarm]; granted on the next check',
    setUp: () => service.missingNow = [AlarmPermission.exactAlarm],
    build: () => permissionBlocFor(service),
    act: (bloc) async {
      bloc.add(const AlarmPermissionsChecked());
      await Future<void>.delayed(Duration.zero);
      service.missingNow = [];
      bloc.add(const AlarmPermissionsChecked());
    },
    expect: () => [
      const AlarmPermissionMissing([AlarmPermission.exactAlarm]),
      const AlarmPermissionGranted(),
    ],
  );

  blocTest<AlarmPermissionBloc, AlarmPermissionState>(
    'a request asks the service, then checks again',
    setUp: () {
      service
        ..missingNow = [
          AlarmPermission.notification,
          AlarmPermission.fullScreen,
        ]
        ..grantOnRequest = true;
    },
    build: () => permissionBlocFor(service),
    act: (bloc) =>
        bloc.add(const AlarmPermissionRequested(AlarmPermission.notification)),
    expect: () => [
      const AlarmPermissionMissing([AlarmPermission.fullScreen]),
    ],
    verify: (_) => expect(service.requested, [AlarmPermission.notification]),
  );
}
