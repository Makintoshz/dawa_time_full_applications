import 'dart:convert';
import 'dart:typed_data';

import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/features/onboarding/data/datasources/device_remote_datasource.dart';
import 'package:app/src/features/onboarding/data/models/registration_model.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.status, this.body, {this.headers = const {}});

  final int status;
  final Object? body;
  final Map<String, List<String>> headers;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
        ...headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Dio dio;
  late _FakeAdapter adapter;

  void answer(
    int status, [
    Object? body,
    Map<String, List<String>> headers = const {},
  ]) {
    adapter = _FakeAdapter(status, body, headers: headers);
    dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = adapter;
  }

  const info = DeviceInfoModel(
    platform: 'ios',
    locale: 'en',
    timezone: 'Asia/Riyadh',
  );

  test('register posts role, platform, locale and timezone', () async {
    answer(201, {
      'device': {'id': '01J', 'role': 'follower'},
      'token': '1|abc',
    });

    final model = await DeviceRemoteDataSourceImpl(dio)
        .register(DeviceRole.follower, info);

    expect(model.token, '1|abc');
    expect(adapter.lastRequest!.method, 'POST');
    expect(adapter.lastRequest!.path, '/devices');
    expect(adapter.lastRequest!.data, {
      'role': 'follower',
      'platform': 'ios',
      'locale': 'en',
      'timezone': 'Asia/Riyadh',
    });
  });

  test('register omits a missing timezone', () async {
    answer(201, {
      'device': {'id': '01J', 'role': 'parent'},
      'token': '1|abc',
    });

    await DeviceRemoteDataSourceImpl(dio).register(
      DeviceRole.parent,
      const DeviceInfoModel(platform: 'android', locale: 'ar'),
    );

    expect((adapter.lastRequest!.data as Map).containsKey('timezone'), isFalse);
  });

  test('register maps 429 and 5xx to exceptions', () async {
    answer(
      429,
      {
        'error': {'code': 'too_many_requests', 'message': 'x'},
      },
      {
        'retry-after': ['60'],
      },
    );
    await expectLater(
      DeviceRemoteDataSourceImpl(dio).register(DeviceRole.parent, info),
      throwsA(isA<RateLimitException>()),
    );

    answer(500, {
      'error': {'code': 'server_error', 'message': 'x'},
    });
    await expectLater(
      DeviceRemoteDataSourceImpl(dio).register(DeviceRole.parent, info),
      throwsA(isA<ServerException>()),
    );
  });

  test('updatePushToken PUTs to devices/me/push-token', () async {
    answer(204);

    await DeviceRemoteDataSourceImpl(dio).updatePushToken('fcm-1');

    expect(adapter.lastRequest!.method, 'PUT');
    expect(adapter.lastRequest!.path, '/devices/me/push-token');
    expect(adapter.lastRequest!.data, {'push_token': 'fcm-1'});
  });

  test('updatePushToken maps 401', () async {
    answer(401, {
      'error': {'code': 'unauthenticated', 'message': 'x'},
    });
    await expectLater(
      DeviceRemoteDataSourceImpl(dio).updatePushToken('fcm-1'),
      throwsA(isA<UnauthorizedException>()),
    );
  });
}
