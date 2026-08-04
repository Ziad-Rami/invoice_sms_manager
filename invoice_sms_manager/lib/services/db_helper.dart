import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Low-level SQLite access. Owns the single [Database] instance, schema
/// creation, and migrations. Repositories (see `repositories/`) sit on top
/// of this and translate raw rows into typed models — this file should
/// stay free of business logic.
class DbHelper {
  DbHelper._internal();
  static final DbHelper instance = DbHelper._internal();

  static const _dbName = 'invoice_sms_manager.db';
  static const _dbVersion = 1;

  static const tableClients = 'clients';
  static const tableInvoiceLog = 'invoice_log';

  Database? _db;

  /// Lazily opens (or returns the cached) database connection.
  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onConfigure: (db) async {
        // Enforce FK constraints (off by default in SQLite).
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableClients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone_number TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $tableInvoiceLog (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_id INTEGER NOT NULL,
        client_name TEXT NOT NULL,
        phone_number TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        status TEXT NOT NULL,
        sent_at TEXT,
        failure_reason TEXT,
        FOREIGN KEY (client_id) REFERENCES $tableClients (id)
          ON DELETE CASCADE
      )
    ''');

    // Speeds up the History screen's date-range and client-name filters.
    await db.execute(
      'CREATE INDEX idx_invoice_log_date ON $tableInvoiceLog (date)',
    );
    await db.execute(
      'CREATE INDEX idx_invoice_log_client ON $tableInvoiceLog (client_id)',
    );
    await db.execute(
      'CREATE INDEX idx_clients_name ON $tableClients (name)',
    );
  }

  /// Closes and clears the cached connection. Mainly useful for tests and
  /// for the "Restore Backup" flow, which replaces the file on disk.
  Future<void> close() async {
    final db = _db;
    if (db != null) {
      await db.close();
      _db = null;
    }
  }

  /// Wipes all rows from both tables without dropping the schema. Used by
  /// the restore-from-backup flow before re-inserting imported rows.
  Future<void> clearAllData() async {
    final db = await database;
    await db.delete(tableInvoiceLog);
    await db.delete(tableClients);
  }
}
