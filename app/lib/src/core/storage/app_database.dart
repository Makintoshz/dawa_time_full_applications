import 'package:sqflite/sqflite.dart';

typedef DatabasePathResolver = Future<String> Function();

final class AppDatabase {
  AppDatabase({required this._factory, required this._path});

  static const String fileName = 'dawa_time.db';
  static const int schemaVersion = 4;

  final DatabaseFactory _factory;
  final DatabasePathResolver _path;
  Future<Database>? _database;

  Future<Database> get database => _database ??= _open();

  Future<Database> _open() async {
    try {
      return await _factory.openDatabase(
        await _path(),
        options: OpenDatabaseOptions(
          version: schemaVersion,
          onCreate: (db, _) async {
            await createSchemaV1(db);
            await upgradeToV2(db);
            await upgradeToV3(db);
            await upgradeToV4(db);
          },
          onUpgrade: (db, oldVersion, _) async {
            if (oldVersion < 2) await upgradeToV2(db);
            if (oldVersion < 3) await upgradeToV3(db);
            if (oldVersion < 4) await upgradeToV4(db);
          },
        ),
      );
    } catch (_) {
      _database = null;
      rethrow;
    }
  }

  Future<void> close() async {
    final pending = _database;
    _database = null;
    if (pending != null) await (await pending).close();
  }

  static Future<void> createSchemaV1(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE sync_state (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        profile_id TEXT NOT NULL,
        display_name TEXT NOT NULL,
        timezone TEXT NOT NULL,
        version INTEGER NOT NULL,
        acked_version INTEGER
      )''');
    await db.execute('''
      CREATE TABLE local_medicines (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        dose TEXT NOT NULL,
        food_relation TEXT NOT NULL,
        start_date TEXT NOT NULL,
        end_date TEXT,
        position INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE local_dose_times (
        medicine_id TEXT NOT NULL,
        time TEXT NOT NULL,
        PRIMARY KEY (medicine_id, time)
      )''');
  }

  static Future<void> upgradeToV2(DatabaseExecutor db) async {
    await db.execute('ALTER TABLE local_medicines ADD COLUMN photo_id TEXT');
  }

  static Future<void> upgradeToV3(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE scheduled_rings (
        ring_id INTEGER PRIMARY KEY,
        platform_id TEXT NOT NULL,
        profile_id TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        ring INTEGER NOT NULL,
        fire_at TEXT NOT NULL,
        body TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE local_confirmations (
        medicine_id TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        taken_at TEXT NOT NULL,
        keep_until TEXT NOT NULL,
        PRIMARY KEY (medicine_id, scheduled_at)
      )''');
  }

  static Future<void> upgradeToV4(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE dose_outbox (
        medicine_id TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        taken_at TEXT NOT NULL,
        PRIMARY KEY (medicine_id, scheduled_at)
      )''');
    await db.execute('''
      INSERT OR IGNORE INTO dose_outbox (medicine_id, scheduled_at, taken_at)
        SELECT medicine_id, scheduled_at, taken_at FROM local_confirmations''');
  }
}
