import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../onboarding/data/datasources/device_local_datasource.dart';
import '../../domain/entities/claim_intent.dart';
import '../../domain/entities/pairing_code.dart';
import '../../domain/entities/pairing_code_status.dart';
import '../../domain/entities/parent_profile_summary.dart';
import '../../domain/repositories/pairing_repository.dart';
import '../datasources/pairing_remote_datasource.dart';

final class PairingRepositoryImpl implements PairingRepository {
  const PairingRepositoryImpl({required this._remote, required this._local});

  final PairingRemoteDataSource _remote;
  final DeviceLocalDataSource _local;

  static const String pairingCodeInvalidCode = 'pairing_code_invalid';

  @override
  Future<Result<String?>> readPairedProfileId() =>
      _run(_local.readPairedProfileId);

  @override
  Future<Result<String?>> fetchAttachedProfileId() => _run(() async {
    final id = await _remote.fetchAttachedProfileId();
    if (id != null) {
      await _cache(id);
    } else {
      await _forget();
    }
    return id;
  });

  @override
  Future<Result<void>> clearPairedProfileId() =>
      _run(_local.clearPairedProfileId);

  @override
  Future<Result<PairingCode>> issueCode() =>
      _run(() async => (await _remote.issueCode()).toEntity());

  @override
  Future<Result<PairingCodeStatus>> checkCode(String id) => _run(() async {
    final status = (await _remote.checkCode(id)).toEntity();
    final profileId = status.profileId;
    if (status.consumed && profileId != null) await _cache(profileId);
    return status;
  });

  @override
  Future<Result<bool>> inspectCode(String code) =>
      _run(() => _remote.inspectCode(code));

  @override
  Future<Result<ParentProfileSummary>> claimCode({
    required String code,
    required ClaimIntent intent,
    String? displayName,
    String? parentProfileId,
  }) => _run(
    () async => (await _remote.claimCode(
      code: code,
      intent: intent,
      displayName: displayName,
      parentProfileId: parentProfileId,
    )).toEntity(),
  );

  Future<void> _cache(String profileId) async {
    try {
      await _local.savePairedProfileId(profileId);
    } catch (_) {}
  }

  Future<void> _forget() async {
    try {
      await _local.clearPairedProfileId();
    } catch (_) {}
  }

  Future<Result<T>> _run<T>(Future<T> Function() action) async {
    try {
      return Ok(await action());
    } catch (e) {
      final failure = exceptionToFailure(e);
      if (failure is ServerFailure && failure.code == pairingCodeInvalidCode) {
        return const Err(PairingCodeInvalidFailure());
      }
      return Err(failure);
    }
  }
}
