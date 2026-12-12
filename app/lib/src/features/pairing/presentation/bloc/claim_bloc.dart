import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../parents/domain/usecases/get_linked_parents.dart';
import '../../domain/entities/claim_intent.dart';
import '../../domain/entities/pairing_code.dart';
import '../../domain/entities/parent_name.dart';
import '../../domain/entities/parent_profile_summary.dart';
import '../../domain/usecases/claim_pairing_code.dart';
import '../../domain/usecases/inspect_pairing_code.dart';

sealed class ClaimEvent extends Equatable {
  const ClaimEvent();

  @override
  List<Object?> get props => const [];
}

final class CodeScanned extends ClaimEvent {
  const CodeScanned(this.raw);

  final String raw;

  @override
  List<Object?> get props => [raw];

  @override
  String toString() => 'CodeScanned()';
}

final class CodeTyped extends ClaimEvent {
  const CodeTyped(this.digits);

  final String digits;

  @override
  List<Object?> get props => [digits];

  @override
  String toString() => 'CodeTyped()';
}

final class CameraDenied extends ClaimEvent {
  const CameraDenied();
}

final class NewParentChosen extends ClaimEvent {
  const NewParentChosen();
}

final class ReplaceDeviceChosen extends ClaimEvent {
  const ReplaceDeviceChosen(this.parent);

  final ParentProfileSummary parent;

  @override
  List<Object?> get props => [parent];
}

final class ParentNameSubmitted extends ClaimEvent {
  const ParentNameSubmitted(this.name);

  final String name;

  @override
  List<Object?> get props => [name];
}

final class ClaimRetried extends ClaimEvent {
  const ClaimRetried();
}

sealed class ClaimState extends Equatable {
  const ClaimState();

  @override
  List<Object?> get props => const [];
}

final class ClaimScanning extends ClaimState {
  const ClaimScanning({this.notOurCode = false});

  final bool notOurCode;

  @override
  List<Object?> get props => [notOurCode];
}

final class ClaimChecking extends ClaimState {
  const ClaimChecking();
}

final class ClaimChoice extends ClaimState {
  const ClaimChoice(this.linkedParents);

  final List<ParentProfileSummary> linkedParents;

  @override
  List<Object?> get props => [linkedParents];
}

final class ClaimNaming extends ClaimState {
  const ClaimNaming({this.error});

  final ParentNameError? error;

  @override
  List<Object?> get props => [error];
}

final class ClaimClaiming extends ClaimState {
  const ClaimClaiming();
}

final class ClaimSucceeded extends ClaimState {
  const ClaimSucceeded(this.profile);

  final ParentProfileSummary profile;

  @override
  List<Object?> get props => [profile];
}

enum ClaimFailureReason { invalidCode, retryable }

final class ClaimFailed extends ClaimState {
  const ClaimFailed(this.reason);

  final ClaimFailureReason reason;

  @override
  List<Object?> get props => [reason];
}

final class ClaimCameraDenied extends ClaimState {
  const ClaimCameraDenied();
}

class ClaimBloc extends Bloc<ClaimEvent, ClaimState> {
  ClaimBloc({
    required this._inspect,
    required this._claim,
    required this._getLinkedParents,
  }) : super(const ClaimScanning()) {
    on<CodeScanned>(_onScanned, transformer: droppable());
    on<CodeTyped>(_onTyped, transformer: droppable());
    on<CameraDenied>((event, emit) => emit(const ClaimCameraDenied()));
    on<NewParentChosen>(_onNewParentChosen);
    on<ReplaceDeviceChosen>(_onReplaceChosen, transformer: droppable());
    on<ParentNameSubmitted>(_onNameSubmitted, transformer: droppable());
    on<ClaimRetried>(_onRetried);
  }

  final InspectPairingCode _inspect;
  final ClaimPairingCode _claim;
  final GetLinkedParents _getLinkedParents;

  String? _code;

  static final RegExp _codeShape = RegExp(r'^[A-Za-z0-9_-]{43}$');

  Future<void> _onScanned(CodeScanned event, Emitter<ClaimState> emit) async {
    if (state is! ClaimScanning) return;
    final raw = event.raw.trim();
    final code = raw.startsWith(PairingCode.qrPrefix)
        ? raw.substring(PairingCode.qrPrefix.length)
        : '';
    if (code.isEmpty) {
      if (state != const ClaimScanning(notOurCode: true)) {
        emit(const ClaimScanning(notOurCode: true));
      }
      return;
    }
    if (!_codeShape.hasMatch(code)) {
      return emit(const ClaimFailed(ClaimFailureReason.invalidCode));
    }
    await _check(code, emit);
  }

  Future<void> _onTyped(CodeTyped event, Emitter<ClaimState> emit) async {
    if (state is! ClaimScanning && state is! ClaimCameraDenied) return;
    final digits = event.digits.trim();
    if (!PairingCode.shortCodeShape.hasMatch(digits)) {
      return emit(const ClaimFailed(ClaimFailureReason.invalidCode));
    }
    await _check(digits, emit);
  }

  Future<void> _check(String code, Emitter<ClaimState> emit) async {
    _code = code;
    emit(const ClaimChecking());
    final inspected = await _inspect(code);
    final inspectFailure = inspected.failureOrNull;
    if (inspectFailure != null) return emit(_failed(inspectFailure));
    final attached = inspected.dataOrNull ?? false;
    if (attached) {
      return _submit(emit, ClaimParams(code: code, intent: ClaimIntent.join));
    }

    final linked = await _getLinkedParents(const NoParams());
    linked.fold(
      (parents) => emit(ClaimChoice(parents)),
      (failure) => emit(_failed(failure)),
    );
  }

  void _onNewParentChosen(NewParentChosen event, Emitter<ClaimState> emit) {
    if (state is ClaimChoice) emit(const ClaimNaming());
  }

  Future<void> _onReplaceChosen(
    ReplaceDeviceChosen event,
    Emitter<ClaimState> emit,
  ) async {
    final code = _code;
    if (state is! ClaimChoice || code == null) return;
    await _submit(
      emit,
      ClaimParams(
        code: code,
        intent: ClaimIntent.replaceDevice,
        parentProfileId: event.parent.id,
      ),
    );
  }

  Future<void> _onNameSubmitted(
    ParentNameSubmitted event,
    Emitter<ClaimState> emit,
  ) async {
    final code = _code;
    if (state is! ClaimNaming || code == null) return;
    final name = event.name.trim();
    final error = ParentNameRule.validate(name);
    if (error != null) return emit(ClaimNaming(error: error));
    await _submit(
      emit,
      ClaimParams(code: code, intent: ClaimIntent.newParent, displayName: name),
    );
  }

  void _onRetried(ClaimRetried event, Emitter<ClaimState> emit) {
    _code = null;
    emit(const ClaimScanning());
  }

  Future<void> _submit(Emitter<ClaimState> emit, ClaimParams params) async {
    emit(const ClaimClaiming());
    final result = await _claim(params);
    result.fold(
      (profile) => emit(ClaimSucceeded(profile)),
      (failure) => emit(_failed(failure)),
    );
  }

  ClaimFailed _failed(Failure failure) => ClaimFailed(
    failure is PairingCodeInvalidFailure || failure is ValidationFailure
        ? ClaimFailureReason.invalidCode
        : ClaimFailureReason.retryable,
  );
}
