import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/start_over_unpaired.dart';

enum StartOverStatus { idle, inProgress, done }

class StartOverCubit extends Cubit<StartOverStatus> {
  StartOverCubit(this._startOver) : super(StartOverStatus.idle);

  final StartOverUnpaired _startOver;

  Future<void> startOver() async {
    if (state != StartOverStatus.idle) return;
    emit(StartOverStatus.inProgress);
    await _startOver(const NoParams());
    emit(StartOverStatus.done);
  }
}
