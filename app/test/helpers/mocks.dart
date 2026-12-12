import 'dart:async';
import 'dart:typed_data';

import 'package:app/src/core/network/connectivity_source.dart';
import 'package:app/src/core/storage/photo_file_store.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/board/data/datasources/board_remote_datasource.dart';
import 'package:app/src/features/board/domain/entities/dose_status.dart';
import 'package:app/src/features/board/domain/entities/today_board.dart';
import 'package:app/src/features/board/domain/repositories/board_repository.dart';
import 'package:app/src/features/board/domain/usecases/get_today_board.dart';
import 'package:app/src/features/medicines/data/datasources/medicines_remote_datasource.dart';
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/features/medicines/domain/entities/medicine_draft.dart';
import 'package:app/src/features/medicines/domain/repositories/medicines_repository.dart';
import 'package:app/src/features/medicines/domain/services/photo_picker.dart';
import 'package:app/src/features/medicines/domain/usecases/delete_medicine.dart';
import 'package:app/src/features/medicines/domain/usecases/get_current_medicine_photo.dart';
import 'package:app/src/features/medicines/domain/usecases/get_medicine_photo.dart';
import 'package:app/src/features/medicines/domain/usecases/get_medicines.dart';
import 'package:app/src/features/medicines/domain/usecases/save_medicine.dart';
import 'package:app/src/features/medicines/domain/usecases/set_medicine_paused.dart';
import 'package:app/src/features/medicines/domain/usecases/upload_medicine_photo.dart';
import 'package:app/src/features/onboarding/data/datasources/device_info_datasource.dart';
import 'package:app/src/features/onboarding/data/datasources/device_local_datasource.dart';
import 'package:app/src/features/onboarding/data/datasources/device_remote_datasource.dart';
import 'package:app/src/features/onboarding/data/models/registration_model.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/domain/entities/device_session.dart';
import 'package:app/src/features/onboarding/domain/repositories/device_repository.dart';
import 'package:app/src/features/onboarding/domain/repositories/push_token_provider.dart';
import 'package:app/src/features/onboarding/domain/usecases/register_device.dart';
import 'package:app/src/features/onboarding/domain/usecases/start_push_token_sync.dart';
import 'package:app/src/features/pairing/data/datasources/pairing_remote_datasource.dart';
import 'package:app/src/features/pairing/domain/entities/claim_intent.dart';
import 'package:app/src/features/pairing/domain/entities/pairing_code.dart';
import 'package:app/src/features/pairing/domain/entities/parent_profile_summary.dart';
import 'package:app/src/features/pairing/domain/repositories/pairing_repository.dart';
import 'package:app/src/features/pairing/domain/services/app_settings_opener.dart';
import 'package:app/src/features/pairing/domain/services/screen_awake.dart';
import 'package:app/src/features/pairing/domain/usecases/check_pairing_code.dart';
import 'package:app/src/features/pairing/domain/usecases/claim_pairing_code.dart';
import 'package:app/src/features/pairing/domain/usecases/get_parent_pairing_state.dart';
import 'package:app/src/features/pairing/domain/usecases/inspect_pairing_code.dart';
import 'package:app/src/features/pairing/domain/usecases/issue_pairing_code.dart';
import 'package:app/src/features/pairing/domain/usecases/recover_replaced_parent_device.dart';
import 'package:app/src/features/pairing/domain/usecases/verify_parent_pairing.dart';
import 'package:app/src/features/parents/data/datasources/parents_remote_datasource.dart';
import 'package:app/src/features/parents/domain/repositories/parents_repository.dart';
import 'package:app/src/features/parents/domain/usecases/get_linked_parents.dart';
import 'package:app/src/features/parents/domain/usecases/unlink_parent.dart';
import 'package:app/src/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:app/src/features/sync/data/datasources/sync_remote_datasource.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart';
import 'package:app/src/features/sync/domain/entities/sync_signal.dart';
import 'package:app/src/features/sync/domain/repositories/sync_repository.dart';
import 'package:app/src/features/sync/domain/services/background_sync_scheduler.dart';
import 'package:app/src/features/sync/domain/services/sync_signal_source.dart';
import 'package:app/src/features/settings/domain/usecases/delete_all_data.dart';
import 'package:app/src/features/settings/domain/usecases/start_over_unpaired.dart';
import 'package:app/src/features/settings/domain/usecases/wipe_local_device.dart';
import 'package:app/src/features/sync/domain/usecases/clear_deleted_profile_data.dart';
import 'package:app/src/features/sync/domain/usecases/clear_local_parent_copy.dart';
import 'package:app/src/features/sync/domain/usecases/forget_deleted_profile.dart';
import 'package:app/src/features/sync/domain/usecases/get_local_snapshot.dart';
import 'package:app/src/features/sync/domain/usecases/handle_sync_signal.dart';
import 'package:app/src/features/sync/domain/usecases/schedule_background_sync.dart';
import 'package:app/src/features/sync/domain/usecases/sync_parent_snapshot.dart';
import 'package:mocktail/mocktail.dart';

class MockDeviceRepository extends Mock implements DeviceRepository {}

class MockDeviceRemoteDataSource extends Mock
    implements DeviceRemoteDataSource {}

class MockDeviceLocalDataSource extends Mock implements DeviceLocalDataSource {}

class MockDeviceInfoDataSource extends Mock implements DeviceInfoDataSource {}

class MockPushTokenProvider extends Mock implements PushTokenProvider {}

class MockRegisterDevice extends Mock implements RegisterDevice {}

class MockStartPushTokenSync extends Mock implements StartPushTokenSync {}

class MockPairingRepository extends Mock implements PairingRepository {}

class MockPairingRemoteDataSource extends Mock
    implements PairingRemoteDataSource {}

class MockParentsRepository extends Mock implements ParentsRepository {}

class MockParentsRemoteDataSource extends Mock
    implements ParentsRemoteDataSource {}

class MockGetParentPairingState extends Mock implements GetParentPairingState {}

class MockIssuePairingCode extends Mock implements IssuePairingCode {}

class MockCheckPairingCode extends Mock implements CheckPairingCode {}

class MockInspectPairingCode extends Mock implements InspectPairingCode {}

class MockClaimPairingCode extends Mock implements ClaimPairingCode {}

class MockGetLinkedParents extends Mock implements GetLinkedParents {}

class MockUnlinkParent extends Mock implements UnlinkParent {}

class MockVerifyParentPairing extends Mock implements VerifyParentPairing {}

class MockRecoverReplacedParentDevice extends Mock
    implements RecoverReplacedParentDevice {}

class MockScreenAwake extends Mock implements ScreenAwake {}

class MockAppSettingsOpener extends Mock implements AppSettingsOpener {}

class MockMedicinesRepository extends Mock implements MedicinesRepository {}

class MockMedicinesRemoteDataSource extends Mock
    implements MedicinesRemoteDataSource {}

class MockGetMedicines extends Mock implements GetMedicines {}

class MockSaveMedicine extends Mock implements SaveMedicine {}

class MockUploadMedicinePhoto extends Mock implements UploadMedicinePhoto {}

class MockGetMedicinePhoto extends Mock implements GetMedicinePhoto {}

class MockPhotoPicker extends Mock implements PhotoPicker {}

class MockSetMedicinePaused extends Mock implements SetMedicinePaused {}

class MockDeleteMedicine extends Mock implements DeleteMedicine {}

class MockGetCurrentMedicinePhoto extends Mock
    implements GetCurrentMedicinePhoto {}

class MockBoardRepository extends Mock implements BoardRepository {}

class MockBoardRemoteDataSource extends Mock implements BoardRemoteDataSource {}

class MockGetTodayBoard extends Mock implements GetTodayBoard {}

final tBoardDoses = [
  BoardDose(
    eventId: '01JEVENT1',
    medicineId: '01JMEDICINE1',
    name: 'دواء الضغط',
    dose: 'حبة واحدة',
    hasPhoto: false,
    time: '08:00',
    scheduledAt: DateTime.utc(2026, 12, 7, 5),
    status: DoseStatus.missed,
  ),
  BoardDose(
    eventId: '01JEVENT2',
    medicineId: '01JMEDICINE2',
    name: 'فيتامين د',
    dose: 'حبتين',
    hasPhoto: true,
    time: '09:30',
    scheduledAt: DateTime.utc(2026, 12, 7, 6, 30),
    status: DoseStatus.takenLate,
    takenAt: DateTime.utc(2026, 12, 7, 7, 10),
  ),
  BoardDose(
    eventId: '01JEVENT3',
    medicineId: '01JMEDICINE3',
    name: 'دواء السكر',
    dose: 'حبة',
    hasPhoto: false,
    time: '13:00',
    scheduledAt: DateTime.utc(2026, 12, 7, 10),
    status: DoseStatus.taken,
    takenAt: DateTime.utc(2026, 12, 7, 10, 2),
  ),
  BoardDose(
    eventId: '01JEVENT4',
    medicineId: '01JMEDICINE1',
    name: 'دواء الضغط',
    dose: 'حبة واحدة',
    hasPhoto: false,
    time: '20:00',
    scheduledAt: DateTime.utc(2026, 12, 7, 17),
    status: DoseStatus.pending,
  ),
];
final tBoard = TodayBoard(
  date: '2026-12-07',
  timezone: 'Asia/Riyadh',
  doses: tBoardDoses,
);
const tEmptyBoard = TodayBoard(
  date: '2026-12-07',
  timezone: 'Asia/Riyadh',
  doses: [],
);

class FakeConnectivitySource implements ConnectivitySource {
  FakeConnectivitySource({this.online = true});

  bool online;
  int checks = 0;
  final StreamController<bool> controller = StreamController<bool>.broadcast();

  void set(bool value) {
    online = value;
    controller.add(value);
  }

  @override
  Future<bool> isOnline() async {
    checks++;
    return online;
  }

  @override
  Stream<bool> watch() async* {
    yield online;
    yield* controller.stream;
  }
}

class FakePhotoFileStore implements PhotoFileStore {
  final Map<String, Uint8List> files = {};

  @override
  Future<String?> pathFor(String photoId) async =>
      files.containsKey(photoId) ? '/photos/$photoId.jpg' : null;

  @override
  Future<void> write(String photoId, Uint8List bytes) async =>
      files[photoId] = bytes;

  @override
  Future<void> deleteAllExcept(Set<String> keep) async =>
      files.removeWhere((id, _) => !keep.contains(id));
}

class MockSyncRepository extends Mock implements SyncRepository {}

class MockSyncRemoteDataSource extends Mock implements SyncRemoteDataSource {}

class MockSyncLocalDataSource extends Mock implements SyncLocalDataSource {}

class MockGetLocalSnapshot extends Mock implements GetLocalSnapshot {}

class MockSyncParentSnapshot extends Mock implements SyncParentSnapshot {}

class MockHandleSyncSignal extends Mock implements HandleSyncSignal {}

class MockClearLocalParentCopy extends Mock implements ClearLocalParentCopy {}

class MockScheduleBackgroundSync extends Mock
    implements ScheduleBackgroundSync {}

class MockClearDeletedProfileData extends Mock
    implements ClearDeletedProfileData {}

class MockForgetDeletedProfile extends Mock implements ForgetDeletedProfile {}

class MockDeleteAllData extends Mock implements DeleteAllData {}

class MockWipeLocalDevice extends Mock implements WipeLocalDevice {}

class MockStartOverUnpaired extends Mock implements StartOverUnpaired {}

class MockBackgroundSyncScheduler extends Mock
    implements BackgroundSyncScheduler {}

class FakeSyncSignalSource implements SyncSignalSource {
  final StreamController<SyncSignal> controller =
      StreamController<SyncSignal>.broadcast();

  @override
  Stream<SyncSignal> get signals => controller.stream;
}

const tParentA = ParentProfileSummary(
  id: '01JPROFILEA',
  displayName: 'الوالدة',
);
const tParentB = ParentProfileSummary(id: '01JPROFILEB', displayName: 'الوالد');
final tPairingCode = PairingCode(
  id: '01JCODE1',
  code: 'A' * 43,
  shortCode: '04827316',
  expiresAt: DateTime.utc(2026, 12, 6, 10, 5),
);
final tPairingCode2 = PairingCode(
  id: '01JCODE2',
  code: 'B' * 43,
  shortCode: '59310264',
  expiresAt: DateTime.utc(2026, 12, 6, 10, 10),
);
const tClaimParams = ClaimParams(code: 'x', intent: ClaimIntent.join);

const tFollowerSession = DeviceSession(
  deviceId: '01JDEVICE',
  role: DeviceRole.follower,
);
const tParentSession = DeviceSession(
  deviceId: '01JPARENT',
  role: DeviceRole.parent,
);
const tDeviceInfo = DeviceInfoModel(
  platform: 'android',
  locale: 'ar',
  timezone: 'Asia/Riyadh',
);
const tRegistration = RegistrationModel(
  deviceId: '01JDEVICE',
  role: DeviceRole.follower,
  token: '1|secret',
);

const tToday = CalendarDate(2026, 12, 6);
const tMedicine = Medicine(
  id: '01JMEDICINE1',
  profileId: '01JPROFILEA',
  name: 'دواء الضغط',
  dose: 'حبة واحدة',
  foodRelation: FoodRelation.any,
  startDate: tToday,
  doseTimes: ['08:00', '20:00'],
);
const tMedicine2 = Medicine(
  id: '01JMEDICINE2',
  profileId: '01JPROFILEA',
  name: 'فيتامين د',
  dose: 'حبتين',
  foodRelation: FoodRelation.after,
  startDate: tToday,
  endDate: CalendarDate(2026, 12, 31),
  doseTimes: ['09:30'],
);
const tPhotoId = '01jphoto0000000000000000aa';
const tPhotoId2 = '01jphoto0000000000000000bb';
const tMedicineWithPhoto = Medicine(
  id: '01JMEDICINE1',
  profileId: '01JPROFILEA',
  name: 'دواء الضغط',
  dose: 'حبة واحدة',
  foodRelation: FoodRelation.any,
  startDate: tToday,
  doseTimes: ['08:00', '20:00'],
  photoId: tPhotoId,
);
const tSnapshot5 = ParentSnapshot(
  profileId: '01JPROFILEA',
  displayName: 'الوالدة',
  timezone: 'Asia/Riyadh',
  version: 5,
  medicines: [tMedicine, tMedicine2],
);
const tSyncSignal6 = SyncSignal(version: 6, profileId: '01JPROFILEA');

final tJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xDB, 1, 2, 3, 0xFF, 0xD9]);

void registerFallbacks() {
  registerFallbackValue((medicineId: 'x', jpeg: Uint8List(0)));
  registerFallbackValue((medicineId: 'x', photoId: 'y'));
  registerFallbackValue((medicineId: 'x', paused: true));
  registerFallbackValue(PhotoSource.camera);
  registerFallbackValue(Uint8List(0));
  registerFallbackValue(
    MedicineDraft.empty(profileId: '01JPROFILEA', today: tToday),
  );
  registerFallbackValue(tSyncSignal6);
  registerFallbackValue(tSnapshot5);
  registerFallbackValue(DeviceRole.follower);
  registerFallbackValue(tDeviceInfo);
  registerFallbackValue(tFollowerSession);
  registerFallbackValue(tClaimParams);
  registerFallbackValue(const NoParams());
  registerFallbackValue(ClaimIntent.join);
}
