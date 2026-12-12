import 'dart:typed_data';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/features/medicines/domain/entities/medicine_draft.dart';
import 'package:app/src/features/medicines/presentation/bloc/medicine_form_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

typedef UploadParams = ({String medicineId, Uint8List jpeg});

final tOtherJpeg = Uint8List.fromList([
  0xFF,
  0xD8,
  0xFF,
  0xDB,
  9,
  8,
  7,
  0xFF,
  0xD9,
]);

void main() {
  late MockSaveMedicine save;
  late MockUploadMedicinePhoto upload;
  late MockSetMedicinePaused setPaused;
  late MockDeleteMedicine delete;
  late FakeConnectivitySource connectivity;

  setUpAll(registerFallbacks);

  setUp(() {
    save = MockSaveMedicine();
    upload = MockUploadMedicinePhoto();
    setPaused = MockSetMedicinePaused();
    delete = MockDeleteMedicine();
    connectivity = FakeConnectivitySource();
  });

  MedicineFormBloc build({bool edit = false}) => MedicineFormBloc(
    save: save,
    uploadPhoto: upload,
    setPaused: setPaused,
    delete: delete,
    connectivity: connectivity,
    profileId: '01JPROFILEA',
    today: tToday,
    initial: edit ? tMedicine : null,
  );

  test('a new form starts today with food «any»; an edit form starts from the medicine', () {
    final fresh = build().state.draft;
    expect(fresh.startDate, tToday);
    expect(fresh.foodRelation, FoodRelation.any);
    expect(fresh.isNew, isTrue);
    expect(
      build(edit: true).state.draft,
      MedicineDraft.fromMedicine(tMedicine),
    );
  });

  blocTest<MedicineFormBloc, MedicineFormState>(
    'submit with errors shows every field message and never calls the API',
    build: build,
    act: (bloc) => bloc
      ..add(MedicineDoseChanged('ب' * 101))
      ..add(const MedicineEndDateChanged(CalendarDate(2026, 12, 1)))
      ..add(const MedicineFormSubmitted()),
    skip: 2,
    expect: () => [
      isA<MedicineFormState>()
          .having((s) => s.showErrors, 'showErrors', isTrue)
          .having(
            (s) => s.errorFor(MedicineField.name),
            'name',
            MedicineFieldError.required,
          )
          .having(
            (s) => s.errorFor(MedicineField.dose),
            'dose',
            MedicineFieldError.tooLong,
          )
          .having(
            (s) => s.errorFor(MedicineField.doseTimes),
            'times',
            MedicineFieldError.timesRequired,
          )
          .having(
            (s) => s.errorFor(MedicineField.endDate),
            'end',
            MedicineFieldError.endBeforeStart,
          ),
    ],
    verify: (_) => verifyNever(() => save(any())),
  );

  blocTest<MedicineFormBloc, MedicineFormState>(
    'a duplicate or a 13th time blocks the save',
    build: build,
    act: (bloc) {
      bloc
        ..add(const MedicineNameChanged('x'))
        ..add(const MedicineDoseChanged('y'))
        ..add(const MedicineTimeAdded('08:00'))
        ..add(const MedicineTimeAdded('08:00'))
        ..add(const MedicineFormSubmitted());
    },
    verify: (bloc) {
      expect(
        bloc.state.errorFor(MedicineField.doseTimes),
        MedicineFieldError.timesDuplicate,
      );
      verifyNever(() => save(any()));
    },
  );

  blocTest<MedicineFormBloc, MedicineFormState>(
    'thirteen times → «12 at most»',
    build: build,
    act: (bloc) {
      bloc
        ..add(const MedicineNameChanged('x'))
        ..add(const MedicineDoseChanged('y'));
      for (var h = 0; h < 13; h++) {
        bloc.add(
          MedicineTimeAdded('${(h + 10).toString().padLeft(2, '0')}:00'),
        );
      }
      bloc.add(const MedicineFormSubmitted());
    },
    verify: (bloc) {
      expect(
        bloc.state.errorFor(MedicineField.doseTimes),
        MedicineFieldError.timesTooMany,
      );
      verifyNever(() => save(any()));
    },
  );

  blocTest<MedicineFormBloc, MedicineFormState>(
    'a valid submit saves the sorted draft and ends saved',
    setUp: () =>
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine)),
    build: build,
    act: (bloc) => bloc
      ..add(const MedicineNameChanged('دواء الضغط'))
      ..add(const MedicineDoseChanged('حبة واحدة'))
      ..add(const MedicineTimeAdded('20:00'))
      ..add(const MedicineTimeAdded('08:00'))
      ..add(const MedicineFormSubmitted()),
    skip: 4,
    expect: () => [
      isA<MedicineFormState>().having(
        (s) => s.status,
        'status',
        MedicineFormStatus.saving,
      ),
      isA<MedicineFormState>()
          .having((s) => s.status, 'status', MedicineFormStatus.saved)
          .having((s) => s.saved, 'saved', tMedicine),
    ],
    verify: (_) {
      final sent =
          verify(() => save(captureAny())).captured.single as MedicineDraft;
      expect(sent.doseTimes, ['08:00', '20:00']);
      expect(sent.startDate, tToday);
      expect(sent.foodRelation, FoodRelation.any);
    },
  );

  for (final failure in const <Failure>[
    NetworkFailure(),
    ServerFailure(),
    ValidationFailure(
      fieldErrors: {
        'name': ['x'],
      },
    ),
  ]) {
    blocTest<MedicineFormBloc, MedicineFormState>(
      'a save failure (${failure.runtimeType}) keeps the draft and is retryable',
      setUp: () =>
          when(() => save(any())).thenAnswer((_) async => Err(failure)),
      build: () => build(edit: true),
      act: (bloc) => bloc
        ..add(const MedicineTimeRemoved(1))
        ..add(const MedicineTimeAdded('21:00'))
        ..add(const MedicineFormSubmitted()),
      skip: 3,
      expect: () => [
        isA<MedicineFormState>()
            .having((s) => s.status, 'status', MedicineFormStatus.failed)
            .having((s) => s.draft.doseTimes, 'times', ['08:00', '21:00'])
            .having((s) => s.draft.name, 'name', 'دواء الضغط'),
      ],
    );
  }

  blocTest<MedicineFormBloc, MedicineFormState>(
    'an edit after a failure leaves the failed state',
    build: build,
    seed: () => MedicineFormState(
      draft: MedicineDraft.fromMedicine(tMedicine),
      status: MedicineFormStatus.failed,
    ),
    act: (bloc) =>
        bloc.add(const MedicineFoodRelationChanged(FoodRelation.before)),
    expect: () => [
      isA<MedicineFormState>()
          .having((s) => s.status, 'status', MedicineFormStatus.editing)
          .having((s) => s.draft.foodRelation, 'food', FoodRelation.before),
    ],
  );

  group('photo', () {
    MedicineFormBloc fillValid(MedicineFormBloc bloc) => bloc
      ..add(const MedicineNameChanged('دواء الضغط'))
      ..add(const MedicineDoseChanged('حبة واحدة'))
      ..add(const MedicineTimeAdded('08:00'))
      ..add(const MedicineTimeAdded('20:00'));

    blocTest<MedicineFormBloc, MedicineFormState>(
      'no new photo → no upload',
      setUp: () =>
          when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine)),
      build: build,
      act: (bloc) => fillValid(bloc)..add(const MedicineFormSubmitted()),
      verify: (bloc) {
        expect(bloc.state.status, MedicineFormStatus.saved);
        verifyNever(() => upload(any()));
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'a picked photo uploads only after the save succeeded, then ends saved with the photo',
      setUp: () {
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        when(() => upload(any()))
            .thenAnswer((_) async => const Ok(tMedicineWithPhoto));
      },
      build: build,
      act: (bloc) => fillValid(bloc)
        ..add(MedicinePhotoPicked(tJpeg))
        ..add(const MedicineFormSubmitted()),
      skip: 5,
      expect: () => [
        isA<MedicineFormState>().having(
          (s) => s.status,
          'status',
          MedicineFormStatus.saving,
        ),
        isA<MedicineFormState>()
            .having((s) => s.status, 'status', MedicineFormStatus.saving)
            .having((s) => s.saved, 'saved', tMedicine),
        isA<MedicineFormState>()
            .having((s) => s.status, 'status', MedicineFormStatus.saved)
            .having((s) => s.saved, 'saved', tMedicineWithPhoto),
      ],
      verify: (_) {
        final params =
            verify(() => upload(captureAny())).captured.single as UploadParams;
        expect(params.medicineId, tMedicine.id);
        expect(params.jpeg, same(tJpeg));
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'a failed save never uploads',
      setUp: () =>
          when(() => save(any()))
              .thenAnswer((_) async => const Err(NetworkFailure())),
      build: build,
      act: (bloc) => fillValid(bloc)
        ..add(MedicinePhotoPicked(tJpeg))
        ..add(const MedicineFormSubmitted()),
      verify: (bloc) {
        expect(bloc.state.status, MedicineFormStatus.failed);
        verifyNever(() => upload(any()));
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'upload timeout keeps the saved medicine in edit mode; retry uploads only, then ends saved',
      setUp: () {
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        var calls = 0;
        when(() => upload(any())).thenAnswer(
          (_) async => calls++ == 0
              ? const Err<Medicine>(NetworkFailure())
              : const Ok(tMedicineWithPhoto),
        );
      },
      build: build,
      act: (bloc) async {
        fillValid(bloc)
          ..add(MedicinePhotoPicked(tJpeg))
          ..add(const MedicineFormSubmitted());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, MedicineFormStatus.editing);
        expect(bloc.state.photoUploadFailed, isTrue);
        expect(bloc.state.saved, tMedicine);
        expect(bloc.state.draft, MedicineDraft.fromMedicine(tMedicine));
        expect(bloc.state.draft.isNew, isFalse);
        bloc.add(const MedicinePhotoUploadRetried());
      },
      verify: (bloc) {
        expect(bloc.state.status, MedicineFormStatus.saved);
        expect(bloc.state.saved, tMedicineWithPhoto);
        verify(() => save(any())).called(1);
        verify(() => upload(any())).called(2);
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'after a failed upload, a new submit updates (never creates) and uploads again',
      setUp: () {
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        when(() => upload(any()))
            .thenAnswer((_) async => const Err<Medicine>(ServerFailure()));
      },
      build: build,
      act: (bloc) async {
        fillValid(bloc)
          ..add(MedicinePhotoPicked(tJpeg))
          ..add(const MedicineFormSubmitted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const MedicineFormSubmitted());
      },
      verify: (bloc) {
        final drafts = verify(() => save(captureAny())).captured
            .cast<MedicineDraft>();
        expect(drafts.map((d) => d.isNew), [true, false]);
        expect(drafts.last.id, tMedicine.id);
        verify(() => upload(any())).called(2);
        expect(bloc.state.photoUploadFailed, isTrue);
        expect(bloc.state.saved, tMedicine);
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'after a failed upload, a newly picked photo keeps the retry, which uploads it without another save',
      setUp: () {
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        var calls = 0;
        when(() => upload(any())).thenAnswer(
          (_) async => calls++ == 0
              ? const Err<Medicine>(NetworkFailure())
              : const Ok(tMedicineWithPhoto),
        );
      },
      build: build,
      act: (bloc) async {
        fillValid(bloc)
          ..add(MedicinePhotoPicked(tJpeg))
          ..add(const MedicineFormSubmitted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(MedicinePhotoPicked(tOtherJpeg));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.photoUploadFailed, isTrue);
        expect(bloc.state.pendingPhoto, same(tOtherJpeg));
        bloc.add(const MedicinePhotoUploadRetried());
      },
      verify: (bloc) {
        verify(() => save(any())).called(1);
        final sent = verify(() => upload(captureAny())).captured
            .cast<UploadParams>();
        expect(sent.map((p) => p.jpeg), [same(tJpeg), same(tOtherJpeg)]);
        expect(bloc.state.status, MedicineFormStatus.saved);
        expect(bloc.state.saved, tMedicineWithPhoto);
      },
    );

    test('copyWith keeps the pending photo unless cleared', () {
      final state = MedicineFormState(
        draft: MedicineDraft.fromMedicine(tMedicine),
        pendingPhoto: tJpeg,
      );
      expect(state.copyWith().pendingPhoto, same(tJpeg));
      expect(state.copyWith(clearPendingPhoto: true).pendingPhoto, isNull);
    });

    blocTest<MedicineFormBloc, MedicineFormState>(
      'retry without a saved medicine does nothing',
      build: build,
      act: (bloc) => bloc
        ..add(MedicinePhotoPicked(tJpeg))
        ..add(const MedicinePhotoUploadRetried()),
      skip: 1,
      expect: () => const <MedicineFormState>[],
      verify: (_) => verifyNever(() => upload(any())),
    );

    test('the form medicine is the saved one, else the edited one', () {
      expect(build(edit: true).state.medicine, tMedicine);
      expect(build().state.medicine, isNull);
    });
  });

  group('pause, resume, delete, offline, lost link', () {
    const paused = Medicine(
      id: '01JMEDICINE1',
      profileId: '01JPROFILEA',
      name: 'دواء الضغط',
      dose: 'حبة واحدة',
      foodRelation: FoodRelation.any,
      startDate: tToday,
      doseTimes: ['08:00', '20:00'],
      paused: true,
    );

    MedicineFormBloc buildWith(Medicine initial) => MedicineFormBloc(
      save: save,
      uploadPhoto: upload,
      setPaused: setPaused,
      delete: delete,
      connectivity: connectivity,
      profileId: '01JPROFILEA',
      today: tToday,
      initial: initial,
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'pause on an active medicine: one pause call, then saved with the paused medicine',
      setUp: () =>
          when(() => setPaused(any()))
              .thenAnswer((_) async => const Ok(paused)),
      build: () => buildWith(tMedicine),
      act: (bloc) => bloc.add(const MedicinePauseToggled()),
      expect: () => [
        isA<MedicineFormState>().having(
          (s) => s.status,
          'status',
          MedicineFormStatus.saving,
        ),
        isA<MedicineFormState>()
            .having((s) => s.status, 'status', MedicineFormStatus.saved)
            .having((s) => s.saved, 'saved', paused),
      ],
      verify: (_) {
        expect(verify(() => setPaused(captureAny())).captured, [
          (medicineId: tMedicine.id, paused: true),
        ]);
        verifyNever(() => save(any()));
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'resume on a paused medicine asks for paused: false',
      setUp: () =>
          when(() => setPaused(any()))
              .thenAnswer((_) async => const Ok(tMedicine)),
      build: () => buildWith(paused),
      act: (bloc) => bloc.add(const MedicinePauseToggled()),
      verify: (bloc) {
        expect(verify(() => setPaused(captureAny())).captured, [
          (medicineId: tMedicine.id, paused: false),
        ]);
        expect(bloc.state.status, MedicineFormStatus.saved);
        expect(bloc.state.saved, tMedicine);
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'a failed pause keeps the form with the neutral action message; the next event clears it',
      setUp: () =>
          when(() => setPaused(any()))
              .thenAnswer((_) async => const Err(ServerFailure())),
      build: () => buildWith(tMedicine),
      act: (bloc) async {
        bloc.add(const MedicinePauseToggled());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, MedicineFormStatus.editing);
        expect(bloc.state.actionFailed, isTrue);
        bloc.add(const MedicineNameChanged('x'));
      },
      verify: (bloc) => expect(bloc.state.actionFailed, isFalse),
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'delete confirmed: one delete call, then deleted',
      setUp: () =>
          when(() => delete(any())).thenAnswer((_) async => const Ok(null)),
      build: () => buildWith(tMedicine),
      act: (bloc) => bloc.add(const MedicineDeleteConfirmed()),
      expect: () => [
        isA<MedicineFormState>().having(
          (s) => s.status,
          'status',
          MedicineFormStatus.saving,
        ),
        isA<MedicineFormState>().having(
          (s) => s.status,
          'status',
          MedicineFormStatus.deleted,
        ),
      ],
      verify: (_) => verify(() => delete(tMedicine.id)).called(1),
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'a network failure on delete keeps the form with the neutral message',
      setUp: () =>
          when(() => delete(any()))
              .thenAnswer((_) async => const Err(NetworkFailure())),
      build: () => buildWith(tMedicine),
      act: (bloc) => bloc.add(const MedicineDeleteConfirmed()),
      verify: (bloc) {
        expect(bloc.state.status, MedicineFormStatus.editing);
        expect(bloc.state.actionFailed, isTrue);
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'pause or delete on a new form does nothing',
      build: build,
      act: (bloc) => bloc
        ..add(const MedicinePauseToggled())
        ..add(const MedicineDeleteConfirmed()),
      expect: () => const <MedicineFormState>[],
      verify: (_) {
        verifyNever(() => setPaused(any()));
        verifyNever(() => delete(any()));
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'offline: save, pause, delete and photo retry are each refused with zero use-case calls',
      setUp: () {
        connectivity.online = false;
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        when(() => upload(any()))
            .thenAnswer((_) async => const Err(NetworkFailure()));
      },
      build: () => buildWith(tMedicine),
      act: (bloc) async {
        bloc.add(const MedicineFormSubmitted());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.offlineBlocked, isTrue);
        expect(bloc.state.status, MedicineFormStatus.editing);
        bloc
          ..add(const MedicinePauseToggled())
          ..add(const MedicineDeleteConfirmed());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.offlineBlocked, isTrue);
      },
      verify: (bloc) {
        expect(connectivity.checks, 3);
        verifyNever(() => save(any()));
        verifyNever(() => setPaused(any()));
        verifyNever(() => delete(any()));
      },
    );

    blocTest<MedicineFormBloc, MedicineFormState>(
      'offline photo retry is refused; back online the save works',
      setUp: () {
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        when(() => upload(any()))
            .thenAnswer((_) async => const Err(NetworkFailure()));
      },
      build: () => buildWith(tMedicine),
      act: (bloc) async {
        bloc
          ..add(MedicinePhotoPicked(tJpeg))
          ..add(const MedicineFormSubmitted());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.photoUploadFailed, isTrue);
        connectivity.online = false;
        bloc.add(const MedicinePhotoUploadRetried());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.offlineBlocked, isTrue);
        connectivity.online = true;
        when(() => upload(any()))
            .thenAnswer((_) async => const Ok(tMedicineWithPhoto));
        bloc.add(const MedicinePhotoUploadRetried());
      },
      verify: (bloc) {
        verify(() => upload(any())).called(2);
        expect(bloc.state.offlineBlocked, isFalse);
        expect(bloc.state.status, MedicineFormStatus.saved);
      },
    );

    for (final (name, arrange, event)
        in <(String, void Function(), MedicineFormEvent)>[
          (
            'save',
            () =>
                when(() => save(any()))
                    .thenAnswer((_) async => const Err(NotFoundFailure())),
            const MedicineFormSubmitted(),
          ),
          (
            'pause',
            () =>
                when(() => setPaused(any()))
                    .thenAnswer((_) async => const Err(NotFoundFailure())),
            const MedicinePauseToggled(),
          ),
          (
            'delete',
            () =>
                when(() => delete(any()))
                    .thenAnswer((_) async => const Err(NotFoundFailure())),
            const MedicineDeleteConfirmed(),
          ),
        ]) {
      blocTest<MedicineFormBloc, MedicineFormState>(
        'a 404 from $name means the link was lost',
        setUp: arrange,
        build: () => buildWith(tMedicine),
        act: (bloc) => bloc.add(event),
        verify: (bloc) =>
            expect(bloc.state.status, MedicineFormStatus.linkLost),
      );
    }

    blocTest<MedicineFormBloc, MedicineFormState>(
      'a 404 from the photo upload means the link was lost; later events are ignored',
      setUp: () {
        when(() => save(any())).thenAnswer((_) async => const Ok(tMedicine));
        when(() => upload(any()))
            .thenAnswer((_) async => const Err(NotFoundFailure()));
      },
      build: () => buildWith(tMedicine),
      act: (bloc) async {
        bloc
          ..add(MedicinePhotoPicked(tJpeg))
          ..add(const MedicineFormSubmitted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const MedicineFormSubmitted());
      },
      verify: (bloc) {
        expect(bloc.state.status, MedicineFormStatus.linkLost);
        verify(() => save(any())).called(1);
      },
    );
  });
}
