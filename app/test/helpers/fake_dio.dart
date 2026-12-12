import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.status, this.body);

  final int status;
  final Object? body;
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
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

({Dio dio, FakeAdapter adapter}) fakeDio(int status, [Object? body]) {
  final adapter = FakeAdapter(status, body);
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
    ..httpClientAdapter = adapter;
  return (dio: dio, adapter: adapter);
}

class BytesAdapter implements HttpClientAdapter {
  BytesAdapter(this.status, this.bytes, {this.contentType = 'image/jpeg'});

  final int status;
  final List<int> bytes;
  final String contentType;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromBytes(
      bytes,
      status,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

({Dio dio, BytesAdapter adapter}) bytesDio(
  int status,
  List<int> bytes, {
  String contentType = 'image/jpeg',
}) {
  final adapter = BytesAdapter(status, bytes, contentType: contentType);
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
    ..httpClientAdapter = adapter;
  return (dio: dio, adapter: adapter);
}
