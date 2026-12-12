import 'dart:typed_data';

import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/medicines/data/repositories/medicines_repository_impl.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/features/medicines/domain/entities/medicine_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockMedicinesRemoteDataSource remote;
  late MedicinesRepositoryImpl repository;

  setUpAll(registerFallbacks);

  setUp(() {
    remote = MockMedicinesRemoteDataSource();
    repository = MedicinesRepositoryImpl(remote);
  });

  test('success wraps the data', () async {
    when(() => remote.fetchMedicines('p'))
        .thenAnswer((_) async => const [tMedicine]);
    when(() => remote.createMedicine(any())).thenAnswer((_) async => tMedicine);

    expect((await repository.getMedicines('p')).dataOrNull, [tMedicine]);
    expect(
      (await repository.createMedicine(
        MedicineDraft.empty(profileId: 'p', today: tToday),
      )).dataOrNull,
      tMedicine,
    );
  });

  test('exceptions become failures', () async {
    when(() => remote.fetchMedicines(any()))
        .thenThrow(const TimeoutException());
    when(() => remote.updateMedicine(any())).thenThrow(
      const ValidationException(
        fieldErrors: {
          'name': ['x'],
        },
      ),
    );

    expect(
      (await repository.getMedicines('p')).failureOrNull,
      const NetworkFailure(),
    );
    final result = await repository.updateMedicine(
      MedicineDraft.fromMedicine(tMedicine),
    );
    expect(result, isA<Err<dynamic>>());
    expect(result.failureOrNull, isA<ValidationFailure>());
  });

  group('photo', () {
    test('upload answers the medicine and caches the picked bytes under the new photo id', () async {
      when(() => remote.uploadPhoto('01JMEDICINE1', tJpeg))
          .thenAnswer((_) async => tMedicineWithPhoto);

      expect(
        (await repository.uploadPhoto('01JMEDICINE1', tJpeg)).dataOrNull,
        tMedicineWithPhoto,
      );
      expect(
        (await repository.getPhoto('01JMEDICINE1', tPhotoId)).dataOrNull,
        tJpeg,
      );
      verifyNever(() => remote.fetchPhoto(any()));
    });

    test('an upload failure becomes a failure', () async {
      when(() => remote.uploadPhoto(any(), any()))
          .thenThrow(const TimeoutException());
      expect(
        (await repository.uploadPhoto('01JMEDICINE1', tJpeg)).failureOrNull,
        const NetworkFailure(),
      );
    });

    test(
      'photos are fetched once per photo id; a new id fetches again',
      () async {
        final first = Uint8List.fromList([1]);
        final second = Uint8List.fromList([2]);
        var calls = 0;
        when(() => remote.fetchPhoto('m'))
            .thenAnswer((_) async => calls++ == 0 ? first : second);

        expect((await repository.getPhoto('m', 'a')).dataOrNull, first);
        expect((await repository.getPhoto('m', 'a')).dataOrNull, first);
        expect((await repository.getPhoto('m', 'b')).dataOrNull, second);
        verify(() => remote.fetchPhoto('m')).called(2);
      },
    );

    test('the cache keeps the 32 most recent photos', () async {
      when(() => remote.fetchPhoto(any()))
          .thenAnswer((_) async => Uint8List.fromList([0]));
      for (var i = 0; i <= MedicinesRepositoryImpl.photoCacheSize; i++) {
        await repository.getPhoto('m$i', 'p$i');
      }
      clearInteractions(remote);

      await repository.getPhoto(
        'm${MedicinesRepositoryImpl.photoCacheSize}',
        'p${MedicinesRepositoryImpl.photoCacheSize}',
      );
      verifyNever(() => remote.fetchPhoto(any()));
      await repository.getPhoto('m0', 'p0');
      verify(() => remote.fetchPhoto('m0')).called(1);
    });

    test('a failed fetch is a failure and is not cached', () async {
      when(() => remote.fetchPhoto('m')).thenThrow(const NotFoundException());
      expect((await repository.getPhoto('m', 'a')).isFailure, isTrue);
      expect((await repository.getPhoto('m', 'a')).isFailure, isTrue);
      verify(() => remote.fetchPhoto('m')).called(2);
    });
  });

  group('pause, resume, delete', () {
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

    test('setPaused picks pause or resume', () async {
      when(() => remote.pauseMedicine('m')).thenAnswer((_) async => paused);
      when(() => remote.resumeMedicine('m')).thenAnswer((_) async => tMedicine);

      expect(
        (await repository.setPaused('m', paused: true)).dataOrNull,
        paused,
      );
      expect(
        (await repository.setPaused('m', paused: false)).dataOrNull,
        tMedicine,
      );
      verify(() => remote.pauseMedicine('m')).called(1);
      verify(() => remote.resumeMedicine('m')).called(1);
    });

    test('delete succeeds; a 404 becomes NotFoundFailure', () async {
      when(() => remote.deleteMedicine('m')).thenAnswer((_) async {});
      when(() => remote.deleteMedicine('gone'))
          .thenThrow(const NotFoundException());
      when(() => remote.pauseMedicine('gone'))
          .thenThrow(const NotFoundException());

      expect((await repository.deleteMedicine('m')).isSuccess, isTrue);
      expect(
        (await repository.deleteMedicine('gone')).failureOrNull,
        const NotFoundFailure(),
      );
      expect(
        (await repository.setPaused('gone', paused: true)).failureOrNull,
        const NotFoundFailure(),
      );
    });
  });

  test(
    'getCurrentPhoto fetches every time, uncached, and maps failures',
    () async {
      when(() => remote.fetchPhoto('m')).thenAnswer((_) async => tJpeg);
      expect((await repository.getCurrentPhoto('m')).dataOrNull, tJpeg);
      expect((await repository.getCurrentPhoto('m')).dataOrNull, tJpeg);
      verify(() => remote.fetchPhoto('m')).called(2);

      when(() => remote.fetchPhoto('gone'))
          .thenThrow(const NotFoundException());
      expect(
        (await repository.getCurrentPhoto('gone')).failureOrNull,
        const NotFoundFailure(),
      );
    },
  );
}
