import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/client.dart';
import '../models/invoice_log.dart';
import '../repositories/client_repository.dart';
import '../repositories/invoice_log_repository.dart';
import '../services/db_helper.dart';

/// Handles exporting the entire local database to a JSON file and
/// restoring it later. JSON (not CSV) is used as the canonical backup
/// format because it can losslessly represent both tables and their
/// relationship in one file; CSV export is offered separately for users
/// who want to open their data in a spreadsheet.
class BackupService {
  final ClientRepository _clientRepo;
  final InvoiceLogRepository _logRepo;

  BackupService({
    ClientRepository? clientRepository,
    InvoiceLogRepository? logRepository,
  })  : _clientRepo = clientRepository ?? ClientRepository(),
        _logRepo = logRepository ?? InvoiceLogRepository();

  /// Exports all clients + invoice logs into a single JSON file and opens
  /// the OS share sheet so the user can save it to Drive, email it, etc.
  Future<File> exportToJson() async {
    final clients = await _clientRepo.getAllClients();
    final logs = await _logRepo.getAllLogs();

    final payload = {
      'export_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'clients': clients.map((c) => c.toMap(includeId: true)).toList(),
      'invoice_logs': logs.map((l) => l.toMap(includeId: true)).toList(),
    };

    final dir = await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/invoice_backup_$timestamp.json');
    await file.writeAsString(jsonEncode(payload));

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Invoice SMS Manager backup',
    );

    return file;
  }

  /// Exports only the invoice history as a flat CSV file (client name,
  /// phone, amount, date, status) — useful for accounting/spreadsheet use.
  Future<File> exportHistoryToCsv() async {
    final logs = await _logRepo.getAllLogs();

    final rows = <List<dynamic>>[
      ['Client Name', 'Phone Number', 'Amount', 'Date', 'Status', 'Sent At'],
      for (final log in logs)
        [
          log.clientName,
          log.phoneNumber,
          log.amount,
          log.date.toIso8601String(),
          log.status.name,
          log.sentAt?.toIso8601String() ?? '',
        ],
    ];

    final csvString = const ListToCsvConverter().convert(rows);

    final dir = await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/invoice_history_$timestamp.csv');
    await file.writeAsString(csvString);

    await Share.shareXFiles([XFile(file.path)], text: 'Invoice history CSV');

    return file;
  }

  /// Opens a file picker restricted to `.json`, parses it, wipes existing
  /// local data, and re-inserts everything from the backup. Returns the
  /// number of clients and logs restored, or null if the user cancelled.
  Future<({int clients, int logs})?> restoreFromJson() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) {
      return null; // User cancelled.
    }

    final file = File(result.files.single.path!);
    final content = await file.readAsString();
    final Map<String, dynamic> payload = jsonDecode(content);

    final clientMaps = (payload['clients'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final logMaps = (payload['invoice_logs'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    final clients = clientMaps
        .map((m) => Client.fromMap(Map<String, Object?>.from(m)))
        .toList();
    final logs = logMaps
        .map((m) => InvoiceLog.fromMap(Map<String, Object?>.from(m)))
        .toList();

    // Wipe then bulk-insert inside repository-level batches (each already
    // transactional) so a restore is effectively atomic per table.
    await DbHelper.instance.clearAllData();
    await _clientRepo.insertMany(clients);
    await _logRepo.insertMany(logs);

    return (clients: clients.length, logs: logs.length);
  }
}
