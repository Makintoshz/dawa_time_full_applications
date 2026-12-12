import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/medicines/presentation/bloc/medicines_list_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockGetMedicines getMedicines;

  setUp(() => getMedicines = MockGetMedicines());

  MedicinesListBloc build() =>
      MedicinesListBloc(getMedicines: getMedicines, profileId: 'p');

  blocTest<MedicinesListBloc, MedicinesListState>(
    'requested: loading then the list of the profile',
    setUp: () =>
        when(() => getMedicines('p'))
            .thenAnswer((_) async => const Ok([tMedicine])),
    build: build,
    act: (bloc) => bloc.add(const MedicinesListRequested()),
    expect: () => [
      const MedicinesListLoaded([tMedicine]),
    ],
    verify: (_) => verify(() => getMedicines('p')).called(1),
  );

  blocTest<MedicinesListBloc, MedicinesListState>(
    'a failed first load shows the retry state',
    setUp: () =>
        when(() => getMedicines('p'))
            .thenAnswer((_) async => const Err(NetworkFailure())),
    build: build,
    act: (bloc) => bloc.add(const MedicinesListRequested()),
    expect: () => [const MedicinesListFailed()],
  );

  blocTest<MedicinesListBloc, MedicinesListState>(
    'a failed refresh keeps the list and completes the spinner',
    setUp: () =>
        when(() => getMedicines('p'))
            .thenAnswer((_) async => const Err(ServerFailure())),
    build: build,
    seed: () => const MedicinesListLoaded([tMedicine]),
    act: (bloc) async {
      final done = Completer<void>();
      bloc.add(MedicinesListRefreshed(done: done));
      await done.future;
    },
    expect: () => const <MedicinesListState>[],
  );

  blocTest<MedicinesListBloc, MedicinesListState>(
    'a refresh replaces the list without the skeleton',
    setUp: () =>
        when(() => getMedicines('p'))
            .thenAnswer((_) async => const Ok([tMedicine, tMedicine2])),
    build: build,
    seed: () => const MedicinesListLoaded([tMedicine]),
    act: (bloc) => bloc.add(const MedicinesListRefreshed()),
    expect: () => [
      const MedicinesListLoaded([tMedicine, tMedicine2]),
    ],
  );

  blocTest<MedicinesListBloc, MedicinesListState>(
    'retry after a failure shows the skeleton again',
    setUp: () =>
        when(() => getMedicines('p')).thenAnswer((_) async => const Ok([])),
    build: build,
    seed: () => const MedicinesListFailed(),
    act: (bloc) => bloc.add(const MedicinesListRequested()),
    expect: () => [const MedicinesListLoading(), const MedicinesListLoaded([])],
  );

  blocTest<MedicinesListBloc, MedicinesListState>(
    'a 404 on load or refresh means the link was lost',
    setUp: () =>
        when(() => getMedicines('p'))
            .thenAnswer((_) async => const Err(NotFoundFailure())),
    build: build,
    seed: () => const MedicinesListLoaded([tMedicine]),
    act: (bloc) => bloc.add(const MedicinesListRefreshed()),
    expect: () => [const MedicinesListLinkLost()],
  );
}
