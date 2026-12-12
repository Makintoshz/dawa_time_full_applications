import 'dart:async';

import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../pairing/domain/entities/parent_profile_summary.dart';
import '../../../parents/domain/usecases/get_linked_parents.dart';
import '../../domain/entities/dose_missed_signal.dart';
import '../../domain/services/missed_dose_notifications.dart';
import '../../domain/services/push_message_source.dart';

abstract interface class MissedDoseNavigator {
  void showParentsList();

  void showParentDetail(ParentProfileSummary parent);
}

final class MissedDoseCoordinator {
  MissedDoseCoordinator({
    required this._notifications,
    required this._messages,
    required this._getLinkedParents,
    required this._isFollower,
    required this._isAndroid,
    required this._navigator,
  });

  final MissedDoseNotifications _notifications;
  final PushMessageSource _messages;
  final GetLinkedParents _getLinkedParents;
  final bool Function() _isFollower;
  final bool _isAndroid;
  final MissedDoseNavigator _navigator;
  final List<StreamSubscription<Map<String, dynamic>>> _subscriptions = [];
  Future<void>? _started;
  bool _launchHandled = false;

  Future<void> start() {
    if (!_isFollower()) return Future<void>.value();
    return _started ??= _start().catchError((Object e) {
      AppLogger.warning('missed-dose setup failed', e);
      _started = null;
    });
  }

  Future<void> _start() async {
    _listen();
    Object? setupError;
    StackTrace? setupStack;
    try {
      if (_isAndroid) {
        await _notifications.initialize(
          onTap: (profileId) => unawaited(open(profileId)),
        );
      } else {
        await _messages.presentForegroundAlerts();
      }
    } catch (e, stack) {
      setupError = e;
      setupStack = stack;
    }
    if (!_launchHandled) {
      _launchHandled = true;
      await _openLaunchTap();
    }
    if (setupError != null) Error.throwWithStackTrace(setupError, setupStack!);
  }

  void _listen() {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions
      ..add(
        _messages.foregroundMessages.listen(_onForeground, onError: _logError),
      )
      ..add(
        _messages.openedMessages.listen((data) {
          final signal = DoseMissedSignal.tryParse(data);
          if (signal != null) unawaited(open(signal.profileId));
        }, onError: _logError),
      );
  }

  Future<void> _openLaunchTap() async {
    final launchedBy = _isAndroid
        ? await _notifications.launchProfileId()
        : null;
    if (launchedBy != null) return open(launchedBy);
    final initial = await _messages.initialMessage();
    final signal = initial == null ? null : DoseMissedSignal.tryParse(initial);
    if (signal != null) await open(signal.profileId);
  }

  void _onForeground(Map<String, dynamic> data) {
    final signal = DoseMissedSignal.tryParse(data);
    if (signal == null || !_isFollower() || !_isAndroid) return;
    unawaited(
      _notifications
          .show(signal)
          .catchError(
            (Object e) =>
                AppLogger.warning('missed-dose notification failed', e),
          ),
    );
  }

  void _logError(Object e) => AppLogger.warning('push stream failed', e);

  Future<void> open(String profileId) async {
    if (!_isFollower()) return;
    final result = await _getLinkedParents(const NoParams());
    ParentProfileSummary? parent;
    for (final candidate
        in result.dataOrNull ?? const <ParentProfileSummary>[]) {
      if (candidate.id == profileId) parent = candidate;
    }
    if (result.isFailure) {
      AppLogger.warning(
        'parents unreadable for a missed-dose tap',
        result.failureOrNull,
      );
    }
    _navigator.showParentsList();
    if (parent != null) _navigator.showParentDetail(parent);
  }

  Future<void> stop() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }
}
