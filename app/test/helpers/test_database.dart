import 'package:app/src/core/storage/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

AppDatabase inMemoryAppDatabase() => AppDatabase(
  factory: nonSharedFfiFactory(),
  path: () async => inMemoryDatabasePath,
);

DatabaseFactory nonSharedFfiFactory() {
  sqfliteFfiInit();
  return _NonSharedFactory(databaseFactoryFfi);
}

class _NonSharedFactory implements DatabaseFactory {
  _NonSharedFactory(this._inner);

  final DatabaseFactory _inner;

  @override
  Future<Database> openDatabase(String path, {OpenDatabaseOptions? options}) =>
      _inner.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: options?.version,
          onConfigure: options?.onConfigure,
          onCreate: options?.onCreate,
          onUpgrade: options?.onUpgrade,
          onDowngrade: options?.onDowngrade,
          onOpen: options?.onOpen,
          readOnly: options?.readOnly ?? false,
          singleInstance: false,
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
