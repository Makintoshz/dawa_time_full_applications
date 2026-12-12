import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/device_role.dart';
import '../../domain/entities/device_session.dart';

abstract interface class DeviceLocalDataSource {
  Future<String?> readToken();

  Future<DeviceSession?> readSession();

  Future<void> saveSession({
    required String token,
    required DeviceSession session,
  });

  Future<void> clearSession();

  Future<String?> readPairedProfileId();

  Future<void> savePairedProfileId(String profileId);

  Future<void> clearPairedProfileId();

  Future<bool> isInstallMarked();

  Future<void> markInstalled();

  Future<void> wipeIdentity();
}

final class DeviceLocalDataSourceImpl implements DeviceLocalDataSource {
  const DeviceLocalDataSourceImpl({
    required FlutterSecureStorage secureStorage,
    required this._prefs,
  }) : _secure = secureStorage;

  final FlutterSecureStorage _secure;
  final SharedPreferences _prefs;

  static const String tokenKey = 'device_token';
  static const String roleKey = 'device_role';
  static const String deviceIdKey = 'device_id';
  static const String installMarkerKey = 'install_marker';
  static const String pairedProfileIdKey = 'paired_profile_id';

  @override
  Future<String?> readToken() => _guard(() => _secure.read(key: tokenKey));

  @override
  Future<DeviceSession?> readSession() => _guard(() async {
    final token = await _secure.read(key: tokenKey);
    final role = DeviceRole.fromWireName(await _secure.read(key: roleKey));
    final id = await _secure.read(key: deviceIdKey);
    if (token == null ||
        token.isEmpty ||
        role == null ||
        id == null ||
        id.isEmpty) {
      return null;
    }
    return DeviceSession(deviceId: id, role: role);
  });

  @override
  Future<void> saveSession({
    required String token,
    required DeviceSession session,
  }) => _guard(() async {
    await _secure.write(key: tokenKey, value: token);
    await _secure.write(key: deviceIdKey, value: session.deviceId);
    await _secure.write(key: roleKey, value: session.role.wireName);
  });

  @override
  Future<void> clearSession() => _guard(() async {
    await _secure.delete(key: roleKey);
    await _secure.delete(key: tokenKey);
    await _secure.delete(key: deviceIdKey);
    await _secure.delete(key: pairedProfileIdKey);
  });

  @override
  Future<String?> readPairedProfileId() => _guard(() async {
    final id = await _secure.read(key: pairedProfileIdKey);
    return (id == null || id.isEmpty) ? null : id;
  });

  @override
  Future<void> savePairedProfileId(String profileId) =>
      _guard(() => _secure.write(key: pairedProfileIdKey, value: profileId));

  @override
  Future<void> clearPairedProfileId() =>
      _guard(() => _secure.delete(key: pairedProfileIdKey));

  @override
  Future<bool> isInstallMarked() async =>
      _prefs.getBool(installMarkerKey) ?? false;

  @override
  Future<void> markInstalled() => _guard(() async {
    final ok = await _prefs.setBool(installMarkerKey, true);
    if (!ok) throw const CacheException();
  });

  @override
  Future<void> wipeIdentity() => _guard(() async {
    Object? error;
    try {
      await clearSession();
    } catch (e) {
      error ??= e;
    }
    try {
      if (!await _prefs.clear()) error ??= const CacheException();
    } catch (e) {
      error ??= e;
    }
    try {
      await markInstalled();
    } catch (e) {
      error ??= e;
    }
    if (error != null) throw error;
  });

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on CacheException {
      rethrow;
    } catch (e) {
      throw CacheException(e);
    }
  }
}
