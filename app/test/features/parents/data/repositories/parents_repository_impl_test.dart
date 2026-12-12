import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/features/pairing/data/models/pairing_models.dart';
import 'package:app/src/features/parents/data/repositories/parents_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockParentsRemoteDataSource remote;

  setUp(() => remote = MockParentsRemoteDataSource());

  test('maps models to entities', () async {
    when(() => remote.fetchLinkedParents()).thenAnswer(
      (_) async => const [
        ParentProfileSummaryModel(id: '01JPROFILEA', displayName: 'الوالدة'),
      ],
    );

    expect(
      (await ParentsRepositoryImpl(remote).getLinkedParents()).dataOrNull,
      [tParentA],
    );
  });

  test('errors become failures', () async {
    when(() => remote.fetchLinkedParents()).thenThrow(const NetworkException());

    expect(
      (await ParentsRepositoryImpl(remote).getLinkedParents()).failureOrNull,
      const NetworkFailure(),
    );
  });

  test('unlinkParent succeeds when the API removes the link', () async {
    when(() => remote.unfollow(any())).thenAnswer((_) async {});

    expect(
      (await ParentsRepositoryImpl(remote).unlinkParent('01JPROFILEA'))
          .isSuccess,
      isTrue,
    );
    verify(() => remote.unfollow('01JPROFILEA')).called(1);
  });

  test('unlinkParent maps 404 to NotFoundFailure', () async {
    when(() => remote.unfollow(any())).thenThrow(const NotFoundException());

    expect(
      (await ParentsRepositoryImpl(remote).unlinkParent('x')).failureOrNull,
      const NotFoundFailure(),
    );
  });
}
