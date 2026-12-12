import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../models/registration_model.dart';

abstract interface class DeviceInfoDataSource {
  Future<DeviceInfoModel> read();
}

typedef TimezoneReader = Future<String> Function();
typedef LocalesReader = List<Locale> Function();

final class DeviceInfoDataSourceImpl implements DeviceInfoDataSource {
  DeviceInfoDataSourceImpl({
    TimezoneReader? readTimezone,
    LocalesReader? readLocales,
    this._platform,
  }) : _readTimezone = readTimezone ?? _platformTimezone,
       _readLocales =
           readLocales ?? (() => PlatformDispatcher.instance.locales);

  final TimezoneReader _readTimezone;
  final LocalesReader _readLocales;
  final TargetPlatform? _platform;

  static Future<String> _platformTimezone() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  @override
  Future<DeviceInfoModel> read() async {
    final platform = (_platform ?? defaultTargetPlatform) == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    final locales = _readLocales();
    final locale = locales.isNotEmpty && locales.first.languageCode == 'en'
        ? 'en'
        : 'ar';
    String? timezone;
    try {
      final zone = await _readTimezone();
      timezone = zone.isEmpty ? null : zone;
    } catch (_) {
      timezone = null;
    }
    return DeviceInfoModel(
      platform: platform,
      locale: locale,
      timezone: timezone,
    );
  }
}
