import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/features/board/domain/entities/dose_status.dart';
import 'package:app/src/features/board/domain/entities/today_summary.dart';
import 'package:app/src/features/parents/data/datasources/parents_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_dio.dart';

void main() {
  test('reads the parents in API order', () async {
    final fake = fakeDio(200, {
      'data': [
        {'id': 'a', 'display_name': 'الوالدة'},
        {'id': 'b', 'display_name': 'الوالد'},
      ],
    });

    final parents = await ParentsRemoteDataSourceImpl(fake.dio)
        .fetchLinkedParents();

    expect(fake.adapter.lastRequest!.path, '/parent-profiles');
    expect(parents.map((p) => p.toEntity().displayName), ['الوالدة', 'الوالد']);
  });

  test('a 500 is a server exception', () async {
    final fake = fakeDio(500, {
      'error': {'code': 'server_error', 'message': 'x'},
    });
    await expectLater(
      ParentsRemoteDataSourceImpl(fake.dio).fetchLinkedParents(),
      throwsA(isA<ServerException>()),
    );
  });

  test('unfollow sends DELETE /parent-profiles/{id}/follow', () async {
    final fake = fakeDio(204);

    await ParentsRemoteDataSourceImpl(fake.dio).unfollow('01JPROFILE');

    expect(fake.adapter.lastRequest!.method, 'DELETE');
    expect(
      fake.adapter.lastRequest!.path,
      '/parent-profiles/01JPROFILE/follow',
    );
  });

  test(
    'unfollow of an unknown or unfollowed parent is a not-found exception',
    () async {
      final fake = fakeDio(404, {
        'error': {'code': 'not_found', 'message': 'x'},
      });
      await expectLater(
        ParentsRemoteDataSourceImpl(fake.dio).unfollow('x'),
        throwsA(isA<NotFoundException>()),
      );
    },
  );

  test('reads today per parent; a missing or invalid today is null', () async {
    final fake = fakeDio(200, {
      'data': [
        {
          'id': 'a',
          'display_name': 'الوالدة',
          'today': {'taken': 2, 'total': 3, 'worst': 'missed'},
        },
        {
          'id': 'b',
          'display_name': 'الوالد',
          'today': {'taken': 0, 'total': 0, 'worst': null},
        },
        {'id': 'c', 'display_name': 'الجدة'},
        {'id': 'd', 'display_name': 'الجد', 'today': 'bad'},
      ],
    });

    final parents = (await ParentsRemoteDataSourceImpl(
      fake.dio,
    ).fetchLinkedParents()).map((p) => p.toEntity()).toList();

    expect(
      parents[0].today,
      const TodaySummary(taken: 2, total: 3, worst: DoseStatus.missed),
    );
    expect(parents[1].today, const TodaySummary(taken: 0, total: 0));
    expect(parents[2].today, isNull);
    expect(parents[3].today, isNull);
    expect(parents.map((p) => p.displayName), [
      'الوالدة',
      'الوالد',
      'الجدة',
      'الجد',
    ]);
  });
}
