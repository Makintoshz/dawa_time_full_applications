import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../../../core/push/firebase_push_service.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/sync_signal.dart';
import '../../domain/services/sync_signal_source.dart';

final class FirebaseSyncSignalSource implements SyncSignalSource {
  FirebaseSyncSignalSource({
    FirebaseInitializer? initializer,
    Stream<Map<String, dynamic>> Function()? messages,
  }) : _initialize = initializer ?? _defaultInitialize,
       _messages =
           messages ??
           (() => FirebaseMessaging.onMessage.map((message) => message.data));

  final FirebaseInitializer _initialize;
  final Stream<Map<String, dynamic>> Function() _messages;

  static Future<void> _defaultInitialize() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  }

  Future<bool> _ready() async {
    try {
      await _initialize();
      return true;
    } catch (e) {
      AppLogger.warning('sync signals skipped: Firebase not configured', e);
      return false;
    }
  }

  @override
  Stream<SyncSignal> get signals => Stream.fromFuture(_ready()).asyncExpand(
    (ready) => ready
        ? _messages()
              .map(SyncSignal.tryParse)
              .where((signal) => signal != null)
              .cast<SyncSignal>()
        : const Stream<SyncSignal>.empty(),
  );
}
