import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/pending_confirmation.dart';
import '../../domain/repositories/confirmation_outbox_repository.dart';
import '../datasources/confirmation_outbox_local_datasource.dart';
import '../datasources/confirmation_remote_datasource.dart';

final class ConfirmationOutboxRepositoryImpl
    implements ConfirmationOutboxRepository {
  ConfirmationOutboxRepositoryImpl({
    required this._local,
    required this._remote,
  });

  static const int batchSize = 100;

  final ConfirmationOutboxLocalDataSource _local;
  final ConfirmationRemoteDataSource _remote;
  Future<void> _tail = Future<void>.value();

  Future<T> _chain<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }

  @override
  Future<Result<void>> send() => _chain(_send);

  Future<Result<void>> _send() async {
    var sent = 0;
    while (true) {
      final List<PendingConfirmation> rows;
      try {
        rows = await _local.oldest(batchSize);
      } catch (e) {
        AppLogger.warning('outbox read failed', e);
        return Err(exceptionToFailure(e));
      }
      if (rows.isEmpty) {
        if (sent > 0) AppLogger.info('outbox sent: $sent');
        return const Ok(null);
      }
      var rejected = false;
      try {
        await _remote.confirm(rows);
      } on ValidationException {
        rejected = true;
      } catch (e) {
        AppLogger.warning('outbox send failed: ${rows.length} kept', e);
        return Err(exceptionToFailure(e));
      }
      try {
        await _local.delete(rows);
      } catch (e) {
        AppLogger.warning('outbox delete failed: ${rows.length}', e);
        return Err(exceptionToFailure(e));
      }
      if (rejected) {
        AppLogger.warning(
          'outbox batch rejected (422): ${rows.length} dropped',
        );
      } else {
        sent += rows.length;
      }
    }
  }
}
