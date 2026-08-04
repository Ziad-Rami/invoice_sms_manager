import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/client_repository.dart';
import '../repositories/invoice_log_repository.dart';
import '../services/backup_service.dart';
import '../services/sms_service.dart';

/// Singleton-style providers for the repository/service layer. Riverpod
/// caches these automatically, so each is only constructed once per app
/// lifetime — no manual dependency-injection container needed.

final clientRepositoryProvider = Provider<ClientRepository>((ref) {
  return ClientRepository();
});

final invoiceLogRepositoryProvider = Provider<InvoiceLogRepository>((ref) {
  return InvoiceLogRepository();
});

final smsServiceProvider = Provider<SmsService>((ref) {
  return SmsService();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService();
});
