import '../../../../core/result/result.dart';
import '../entities/parent_snapshot.dart';

abstract interface class SyncRepository {
  Future<Result<ParentSnapshot?>> sync();

  Future<Result<ParentSnapshot?>> readLocal();

  Future<Result<void>> clearLocal();
}
