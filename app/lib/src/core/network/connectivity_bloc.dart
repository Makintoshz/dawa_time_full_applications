import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'connectivity_source.dart';

sealed class ConnectivityEvent extends Equatable {
  const ConnectivityEvent();

  @override
  List<Object?> get props => const [];
}

final class _ConnectivityChanged extends ConnectivityEvent {
  const _ConnectivityChanged(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

final class ConnectivityState extends Equatable {
  const ConnectivityState({this.online = true});

  final bool online;

  @override
  List<Object?> get props => [online];
}

class ConnectivityBloc extends Bloc<ConnectivityEvent, ConnectivityState> {
  ConnectivityBloc({required ConnectivitySource source})
    : super(const ConnectivityState()) {
    on<_ConnectivityChanged>(
      (event, emit) => emit(ConnectivityState(online: event.online)),
    );
    _subscription = source.watch().listen(
      (online) => add(_ConnectivityChanged(online)),
      onError: (Object _) {},
    );
  }

  late final StreamSubscription<bool> _subscription;

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
