import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/usecases/get_device_session.dart';
import '../../domain/usecases/reset_on_fresh_install.dart';
import '../../domain/usecases/start_push_token_sync.dart';
import 'session_event.dart';
import 'session_state.dart';

class SessionBloc extends Bloc<SessionEvent, SessionState> {
  SessionBloc({
    required SessionState initial,
    required this._startPushTokenSync,
  }) : super(initial) {
    on<SessionRegistered>(_onRegistered);
    on<SessionCleared>((_, emit) => emit(const SessionUnregistered()));
  }

  final StartPushTokenSync _startPushTokenSync;

  void _onRegistered(SessionRegistered event, Emitter<SessionState> emit) {
    emit(SessionActive(event.role));
    unawaited(_startPushTokenSync(const NoParams()));
  }
}

Future<SessionState> loadInitialSessionState({
  required ResetOnFreshInstall resetOnFreshInstall,
  required GetDeviceSession getDeviceSession,
}) async {
  final reset = await resetOnFreshInstall(const NoParams());
  if (reset case Err(:final failure)) {
    AppLogger.warning('fresh-install reset failed: $failure');
    return const SessionUnregistered();
  }
  final session = await getDeviceSession(const NoParams());
  return session.fold(
    (value) =>
        value == null ? const SessionUnregistered() : SessionActive(value.role),
    (failure) {
      AppLogger.warning('reading the device session failed: $failure');
      return const SessionUnregistered();
    },
  );
}
