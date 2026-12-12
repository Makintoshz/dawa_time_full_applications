import '../entities/sync_signal.dart';

abstract interface class SyncSignalSource {
  Stream<SyncSignal> get signals;
}
