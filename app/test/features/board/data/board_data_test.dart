import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/board/data/datasources/board_remote_datasource.dart';
import 'package:app/src/features/board/data/models/today_board_model.dart';
import 'package:app/src/features/board/data/repositories/board_repository_impl.dart';
import 'package:app/src/features/board/domain/entities/dose_status.dart';
import 'package:app/src/features/board/domain/entities/today_board.dart';
import 'package:app/src/features/board/domain/entities/today_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_dio.dart';
import '../../../helpers/mocks.dart';

Map<String, Object?> _row({Map<String, Object?> overrides = const {}}) => {
  'event_id': '01jevent1',
  'medicine_id': '01jmedicine1',
  'name': 'دواء الضغط',
  'dose': 'حبة واحدة',
  'has_photo': true,
  'time': '08:00',
  'scheduled_at': '2026-12-07T05:00:00Z',
  'status': 'taken_late',
  'taken_at': '2026-12-07T06:10:00Z',
  ...overrides,
};

void main() {
  group('TodayBoardModel', () {
    test('parses every field; times are UTC', () {
      final board = TodayBoardModel.fromJson({
        'date': '2026-12-07',
        'timezone': 'Asia/Riyadh',
        'doses': [
          _row(),
          _row(
            overrides: {
              'event_id': 'e2',
              'status': 'pending',
              'taken_at': null,
              'has_photo': false,
            },
          ),
        ],
      });

      expect(board.date, '2026-12-07');
      expect(board.timezone, 'Asia/Riyadh');
      expect(
        board.doses.first,
        BoardDose(
          eventId: '01jevent1',
          medicineId: '01jmedicine1',
          name: 'دواء الضغط',
          dose: 'حبة واحدة',
          hasPhoto: true,
          time: '08:00',
          scheduledAt: DateTime.utc(2026, 12, 7, 5),
          status: DoseStatus.takenLate,
          takenAt: DateTime.utc(2026, 12, 7, 6, 10),
        ),
      );
      expect(board.doses.first.scheduledAt.isUtc, isTrue);
      expect(board.doses[1].status, DoseStatus.pending);
      expect(board.doses[1].takenAt, isNull);
    });

    test('every status maps; an unknown status or a missing field is a parsing error', () {
      expect(
        DoseStatus.values.map((s) => DoseStatus.tryParse(s.apiValue)),
        DoseStatus.values,
      );
      expect(DoseStatus.tryParse('skipped'), isNull);

      for (final bad in <Map<String, Object?>>[
        _row(overrides: {'status': 'skipped'}),
        _row(overrides: {'has_photo': 'yes'}),
        _row(overrides: {'scheduled_at': 'soon'}),
        _row(overrides: {'taken_at': 'later'}),
        _row(overrides: {'event_id': ''}),
        {..._row()}..remove('time'),
      ]) {
        expect(
          () => TodayBoardModel.fromJson({
            'date': '2026-12-07',
            'timezone': 'Asia/Riyadh',
            'doses': [bad],
          }),
          throwsA(isA<ParsingException>()),
          reason: '$bad',
        );
      }
      expect(
        () => TodayBoardModel.fromJson({'date': '2026-12-07'}),
        throwsA(isA<ParsingException>()),
      );
      expect(
        () => TodayBoardModel.fromJson(null),
        throwsA(isA<ParsingException>()),
      );
    });
  });

  group('TodaySummaryModel (lenient)', () {
    test('parses the four contract shapes', () {
      expect(
        TodaySummaryModel.tryParse({'taken': 2, 'total': 3, 'worst': 'missed'}),
        const TodaySummary(taken: 2, total: 3, worst: DoseStatus.missed),
      );
      expect(
        TodaySummaryModel.tryParse({
          'taken': 1,
          'total': 1,
          'worst': 'taken_late',
        }),
        const TodaySummary(taken: 1, total: 1, worst: DoseStatus.takenLate),
      );
      expect(
        TodaySummaryModel.tryParse({'taken': 0, 'total': 0, 'worst': null}),
        const TodaySummary(taken: 0, total: 0),
      );
    });

    test('missing or invalid values are null', () {
      for (final bad in <Object?>[
        null,
        'x',
        {'taken': 1, 'total': 2},
        {'taken': '1', 'total': 2, 'worst': 'pending'},
        {'taken': 1, 'total': 2, 'worst': 'bad'},
        {'taken': 3, 'total': 2, 'worst': 'taken'},
        {'taken': 0, 'total': 0, 'worst': 'missed'},
      ]) {
        expect(TodaySummaryModel.tryParse(bad), isNull, reason: '$bad');
      }
    });
  });

  group('BoardRemoteDataSource', () {
    test('GET /parent-profiles/{id}/board', () async {
      final fake = fakeDio(200, {
        'date': '2026-12-07',
        'timezone': 'Asia/Riyadh',
        'doses': <Object>[],
      });

      final board = await BoardRemoteDataSourceImpl(fake.dio)
          .fetchTodayBoard('01JPROFILEA');

      expect(fake.adapter.lastRequest!.method, 'GET');
      expect(
        fake.adapter.lastRequest!.path,
        '/parent-profiles/01JPROFILEA/board',
      );
      expect(board.doses, isEmpty);
    });

    test('404 is a not-found exception; 500 a server exception', () async {
      await expectLater(
        BoardRemoteDataSourceImpl(
          fakeDio(404, {
            'error': {'code': 'not_found', 'message': 'x'},
          }).dio,
        ).fetchTodayBoard('x'),
        throwsA(isA<NotFoundException>()),
      );
      await expectLater(
        BoardRemoteDataSourceImpl(
          fakeDio(500, {
            'error': {'code': 'server_error', 'message': 'x'},
          }).dio,
        ).fetchTodayBoard('x'),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('BoardRepositoryImpl', () {
    late MockBoardRemoteDataSource remote;

    setUp(() => remote = MockBoardRemoteDataSource());

    test('Ok with the board', () async {
      when(() => remote.fetchTodayBoard('p')).thenAnswer((_) async => tBoard);
      final result = await BoardRepositoryImpl(remote).getTodayBoard('p');
      expect(result.dataOrNull, tBoard);
    });

    test('exceptions map to failures', () async {
      final cases = <Exception, Failure>{
        const NotFoundException(): const NotFoundFailure(),
        const NetworkException(): const NetworkFailure(),
        const ServerException(statusCode: 500): const ServerFailure(),
      };
      for (final MapEntry(key: exception, value: failure) in cases.entries) {
        when(() => remote.fetchTodayBoard('p')).thenThrow(exception);
        final result = await BoardRepositoryImpl(remote).getTodayBoard('p');
        expect(result, isA<Err<TodayBoard>>());
        expect(result.failureOrNull, failure);
      }
    });
  });
}
