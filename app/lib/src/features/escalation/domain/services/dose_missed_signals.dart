import '../entities/dose_missed_signal.dart';
import 'push_message_source.dart';

class DoseMissedSignals {
  const DoseMissedSignals(this._source);

  final PushMessageSource _source;

  Stream<DoseMissedSignal> get stream => _source.foregroundMessages
      .map(DoseMissedSignal.tryParse)
      .where((s) => s != null)
      .cast<DoseMissedSignal>();
}
