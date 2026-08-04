import '../models/invoice_log.dart';
import '../services/db_helper.dart';

/// Typed data-access layer for [InvoiceLog] records — the history/audit
/// trail of every SMS ever attempted.
class InvoiceLogRepository {
  final DbHelper _dbHelper;

  InvoiceLogRepository({DbHelper? dbHelper})
      : _dbHelper = dbHelper ?? DbHelper.instance;

  Future<InvoiceLog> insertLog(InvoiceLog log) async {
    final db = await _dbHelper.database;
    final id = await db.insert(
      DbHelper.tableInvoiceLog,
      log.toMap(includeId: false),
    );
    return log.copyWith(id: id);
  }

  Future<void> updateLog(InvoiceLog log) async {
    if (log.id == null) {
      throw ArgumentError('Cannot update a log without an id');
    }
    final db = await _dbHelper.database;
    await db.update(
      DbHelper.tableInvoiceLog,
      log.toMap(includeId: false),
      where: 'id = ?',
      whereArgs: [log.id],
    );
  }

  /// Returns all invoice logs, most recent first.
  Future<List<InvoiceLog>> getAllLogs() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DbHelper.tableInvoiceLog,
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(InvoiceLog.fromMap).toList();
  }

  /// Flexible filter query backing the History screen. All params are
  /// optional and combine with AND. `searchQuery` matches client name
  /// (case-insensitive, partial match).
  Future<List<InvoiceLog>> getFilteredLogs({
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
    InvoiceStatus? status,
  }) async {
    final db = await _dbHelper.database;
    final where = <String>[];
    final args = <Object?>[];

    if (startDate != null) {
      where.add('date >= ?');
      args.add(_startOfDay(startDate).toIso8601String());
    }
    if (endDate != null) {
      where.add('date <= ?');
      args.add(_endOfDay(endDate).toIso8601String());
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      where.add('LOWER(client_name) LIKE ?');
      args.add('%${searchQuery.trim().toLowerCase()}%');
    }
    if (status != null) {
      where.add('status = ?');
      args.add(status.name);
    }

    final rows = await db.query(
      DbHelper.tableInvoiceLog,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args,
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(InvoiceLog.fromMap).toList();
  }

  /// Sum of amounts for logs matching today's date — powers the Home
  /// screen's live analytics card without pulling every row into Dart.
  Future<double> getTotalAmountForDate(DateTime date) async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery(
      '''
      SELECT SUM(amount) as total FROM ${DbHelper.tableInvoiceLog}
      WHERE date >= ? AND date <= ?
      ''',
      [_startOfDay(date).toIso8601String(), _endOfDay(date).toIso8601String()],
    );
    final total = result.first['total'];
    return (total as num?)?.toDouble() ?? 0.0;
  }

  Future<void> insertMany(List<InvoiceLog> logs) async {
    final db = await _dbHelper.database;
    final batch = db.batch();
    for (final log in logs) {
      batch.insert(DbHelper.tableInvoiceLog, log.toMap(includeId: true));
    }
    await batch.commit(noResult: true);
  }

  DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _endOfDay(DateTime d) =>
      DateTime(d.year, d.month, d.day, 23, 59, 59, 999);
}
