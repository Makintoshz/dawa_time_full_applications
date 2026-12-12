import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../pairing/domain/services/app_settings_opener.dart';
import '../../domain/services/notification_permission_source.dart';

sealed class NotificationPermissionEvent extends Equatable {
  const NotificationPermissionEvent();

  @override
  List<Object?> get props => [];
}

final class NotificationPermissionChecked extends NotificationPermissionEvent {
  const NotificationPermissionChecked();
}

final class NotificationPermissionFirstLinked
    extends NotificationPermissionEvent {
  const NotificationPermissionFirstLinked();
}

final class NotificationPermissionSettingsOpened
    extends NotificationPermissionEvent {
  const NotificationPermissionSettingsOpened();
}

enum NotificationPermissionStatus { unknown, granted, missing }

final class NotificationPermissionState extends Equatable {
  const NotificationPermissionState(this.status);

  final NotificationPermissionStatus status;

  bool get showHint => status == NotificationPermissionStatus.missing;

  @override
  List<Object?> get props => [status];
}

class NotificationPermissionBloc
    extends Bloc<NotificationPermissionEvent, NotificationPermissionState> {
  NotificationPermissionBloc({required this._source, required this._settings})
    : super(
        const NotificationPermissionState(NotificationPermissionStatus.unknown),
      ) {
    on<NotificationPermissionChecked>((event, emit) => _check(emit));
    on<NotificationPermissionFirstLinked>(_onFirstLinked);
    on<NotificationPermissionSettingsOpened>((event, emit) => _settings.open());
  }

  final NotificationPermissionSource _source;
  final AppSettingsOpener _settings;

  Future<void> _check(Emitter<NotificationPermissionState> emit) async {
    final granted = await _guard(_source.isGranted);
    emit(
      NotificationPermissionState(
        granted
            ? NotificationPermissionStatus.granted
            : NotificationPermissionStatus.missing,
      ),
    );
  }

  Future<void> _onFirstLinked(
    NotificationPermissionFirstLinked event,
    Emitter<NotificationPermissionState> emit,
  ) async {
    if (!await _guard(_source.wasAsked)) {
      await _guard(() async {
        await _source.markAsked();
        return true;
      });
      await _guard(_source.request);
    }
    await _check(emit);
  }

  static Future<bool> _guard(Future<bool> Function() body) async {
    try {
      return await body();
    } catch (_) {
      return false;
    }
  }
}
