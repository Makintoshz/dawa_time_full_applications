import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../alarms/domain/usecases/cancel_all_alarms.dart';
import '../../../alarms/domain/usecases/clear_local_confirmations.dart';
import '../../../escalation/domain/services/missed_dose_notifications.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../../../onboarding/domain/repositories/device_repository.dart';
import '../../../onboarding/domain/repositories/push_token_provider.dart';
import '../../../sync/domain/usecases/clear_local_parent_copy.dart';

class WipeLocalDevice implements UseCase<void, DeviceRole> {
  const WipeLocalDevice({
    required this._pushTokens,
    required this._cancelAlarms,
    required this._notifications,
    required this._isAndroid,
    required this._clearLocal,
    required this._clearConfirmations,
    required this._devices,
  });

  final PushTokenProvider _pushTokens;
  final CancelAllAlarms _cancelAlarms;
  final MissedDoseNotifications _notifications;
  final bool Function() _isAndroid;
  final ClearLocalParentCopy _clearLocal;
  final ClearLocalConfirmations _clearConfirmations;
  final DeviceRepository _devices;

  @override
  Future<Result<void>> call(DeviceRole role) async {
    final parent = role == DeviceRole.parent;
    await _step('wipe: push token stop failed', () async {
      await _pushTokens.stop();
      return const Ok(null);
    });
    if (parent) {
      await _step(
        'wipe: alarm cancel failed',
        () => _cancelAlarms(const NoParams()),
      );
    }
    if (!parent && _safeIsAndroid()) {
      await _step('wipe: notification cancel failed', () async {
        await _notifications.cancelAll();
        return const Ok(null);
      });
    }
    await _step('wipe: local copy failed', () => _clearLocal(const NoParams()));
    await _step(
      'wipe: confirmations failed',
      () => _clearConfirmations(const NoParams()),
    );
    if (parent) {
      await _step(
        'wipe: alarm re-cancel failed',
        () => _cancelAlarms(const NoParams()),
      );
    }
    await _step('wipe: identity failed', _devices.wipeIdentity);
    return const Ok(null);
  }

  bool _safeIsAndroid() {
    try {
      return _isAndroid();
    } catch (_) {
      return false;
    }
  }

  static Future<void> _step(
    String message,
    Future<Result<void>> Function() run,
  ) async {
    try {
      final result = await run();
      if (result case Err(:final failure)) AppLogger.warning(message, failure);
    } catch (e) {
      AppLogger.warning(message, e);
    }
  }
}
