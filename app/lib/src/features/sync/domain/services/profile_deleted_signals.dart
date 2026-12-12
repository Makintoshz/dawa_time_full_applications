import '../../../escalation/domain/services/push_message_source.dart';
import '../entities/profile_deleted_signal.dart';

class ProfileDeletedSignals {
  const ProfileDeletedSignals(this._source);

  final PushMessageSource _source;

  Stream<ProfileDeletedSignal> get stream => _source.foregroundMessages
      .map(ProfileDeletedSignal.tryParse)
      .where((s) => s != null)
      .cast<ProfileDeletedSignal>();
}
