import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/medicines/domain/entities/medicine_draft.dart';
import 'package:app/src/features/medicines/domain/usecases/save_medicine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockMedicinesRepository repository;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockMedicinesRepository();
    when(() => repository.createMedicine(any()))
        .thenAnswer((_) async => const Ok(tMedicine));
    when(() => repository.updateMedicine(any()))
        .thenAnswer((_) async => const Ok(tMedicine));
  });

  test('a draft without an id is created', () async {
    final draft = MedicineDraft.empty(profileId: 'p', today: tToday);
    await SaveMedicine(repository)(draft);
    verify(() => repository.createMedicine(draft)).called(1);
    verifyNever(() => repository.updateMedicine(any()));
  });

  test('a draft with an id is updated', () async {
    final draft = MedicineDraft.fromMedicine(tMedicine);
    await SaveMedicine(repository)(draft);
    verify(() => repository.updateMedicine(draft)).called(1);
    verifyNever(() => repository.createMedicine(any()));
  });
}
