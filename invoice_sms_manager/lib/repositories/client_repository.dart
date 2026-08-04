import '../models/client.dart';
import '../services/db_helper.dart';

/// Typed data-access layer for [Client] records. UI and providers should
/// never touch `sqflite` or [DbHelper] directly — everything goes through
/// here, so the storage engine can be swapped later without touching
/// business logic.
class ClientRepository {
  final DbHelper _dbHelper;

  ClientRepository({DbHelper? dbHelper}) : _dbHelper = dbHelper ?? DbHelper.instance;

  Future<List<Client>> getAllClients() async {
    final db = await _dbHelper.database;
    final rows = await db.query(DbHelper.tableClients, orderBy: 'name ASC');
    return rows.map(Client.fromMap).toList();
  }

  Future<Client?> getClientById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DbHelper.tableClients,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Client.fromMap(rows.first);
  }

  Future<Client> insertClient(Client client) async {
    final db = await _dbHelper.database;
    final id = await db.insert(
      DbHelper.tableClients,
      client.toMap(includeId: false),
    );
    return client.copyWith(id: id);
  }

  Future<void> updateClient(Client client) async {
    if (client.id == null) {
      throw ArgumentError('Cannot update a client without an id');
    }
    final db = await _dbHelper.database;
    await db.update(
      DbHelper.tableClients,
      client.toMap(includeId: false),
      where: 'id = ?',
      whereArgs: [client.id],
    );
  }

  /// Deletes a client. Because `invoice_log.client_id` has
  /// `ON DELETE CASCADE`, this also removes their historical invoice
  /// records. Callers should confirm this with the user before calling.
  Future<void> deleteClient(int id) async {
    final db = await _dbHelper.database;
    await db.delete(DbHelper.tableClients, where: 'id = ?', whereArgs: [id]);
  }

  /// Bulk-insert used by the "Restore Backup" flow. Runs inside a single
  /// transaction so a partial failure doesn't leave a half-restored table.
  Future<void> insertMany(List<Client> clients) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final client in clients) {
      batch.insert(DbHelper.tableClients, client.toMap(includeId: true));
    }
    await batch.commit(noResult: true);
  }
}
