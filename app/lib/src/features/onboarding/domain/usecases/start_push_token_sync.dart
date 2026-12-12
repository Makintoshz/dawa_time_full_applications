import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../repositories/device_repository.dart';
import '../repositories/push_token_provider.dart';

class StartPushTokenSync implements UseCase<void, NoParams> {
  const StartPushTokenSync(this._repository, this._pushTokens);

  final DeviceRepository _repository;
  final PushTokenProvider _pushTokens;

  @override
  Future<Result<void>> call(NoParams params) async {
    await _pushTokens.start(_upload);
    return const Ok(null);
  }

  Future<void> _upload(String pushToken) async {
    final result = await _repository.uploadPushToken(pushToken);
    if (result case Err(:final failure)) {
      AppLogger.warning('push token upload failed: $failure');
    }
  }
}
