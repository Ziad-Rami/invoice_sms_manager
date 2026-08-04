import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/invoice_log.dart';
import '../models/send_queue_item.dart';
import '../repositories/invoice_log_repository.dart';
import '../services/sms_service.dart';
import 'core_providers.dart';
import 'send_queue_provider.dart';

/// Progress snapshot for the Send Status screen's progress bar / label.
class SendProgress {
  final int completed;
  final int total;
  final bool isRunning;

  const SendProgress({
    required this.completed,
    required this.total,
    required this.isRunning,
  });

  static const idle = SendProgress(completed: 0, total: 0, isRunning: false);

  double get fraction => total == 0 ? 0 : completed / total;
}

/// Orchestrates sending SMS invoices to every "ready" client in
/// [sendQueueProvider], persisting an [InvoiceLog] row per client as each
/// send completes, and exposing live [SendProgress] for the UI.
///
/// Sends run **sequentially** (not in parallel) deliberately: Android's
/// SmsManager and several carriers throttle/drop rapid-fire native SMS
/// sends from a single app, so a small delay between sends measurably
/// improves real-world delivery reliability for bulk invoice runs.
class SendOrchestratorNotifier extends Notifier<SendProgress> {
  @override
  SendProgress build() => SendProgress.idle;

  Future<void> sendBatch() async {
    final queueNotifier = ref.read(sendQueueProvider.notifier);
    final smsService = ref.read(smsServiceProvider);
    final logRepo = ref.read(invoiceLogRepositoryProvider);

    final items = ref.read(sendQueueProvider).where((i) => i.isReadyToSend).toList();
    if (items.isEmpty) return;

    queueNotifier.resetStatusesToPending();
    state = SendProgress(completed: 0, total: items.length, isRunning: true);

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      await _sendSingle(item, smsService, logRepo, queueNotifier);
      state = SendProgress(
        completed: i + 1,
        total: items.length,
        isRunning: i + 1 < items.length,
      );

      // Small pacing delay between sends (see class doc) — skipped after
      // the final item so we don't add a pointless trailing wait.
      if (i < items.length - 1) {
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }
  }

  /// Retries exactly one failed client without touching the rest of the
  /// queue or the progress bar's completed/total counts for other items.
  Future<void> retrySingle(int clientId) async {
    final queueNotifier = ref.read(sendQueueProvider.notifier);
    final smsService = ref.read(smsServiceProvider);
    final logRepo = ref.read(invoiceLogRepositoryProvider);

    final item = ref.read(sendQueueProvider).firstWhere(
          (i) => i.client.id == clientId,
          orElse: () => throw StateError('Client not found in queue'),
        );

    queueNotifier.updateSendStatus(clientId, InvoiceStatus.pending);
    await _sendSingle(item, smsService, logRepo, queueNotifier);
  }

  Future<void> _sendSingle(
    SendQueueItem item,
    SmsService smsService,
    InvoiceLogRepository logRepo,
    SendQueueNotifier queueNotifier,
  ) async {
    final clientId = item.client.id;
    if (clientId == null) return;

    final amount = item.parsedAmount ?? 0;
    final date = DateTime.now();
    final message = smsService.buildInvoiceMessage(
      clientName: item.client.name,
      date: date,
      amount: amount,
    );

    final result = await smsService.sendSms(
      phoneNumber: item.client.phoneNumber,
      message: message,
    );

    final status = result.success ? InvoiceStatus.sent : InvoiceStatus.failed;

    queueNotifier.updateSendStatus(
      clientId,
      status,
      failureReason: result.success ? null : result.errorMessage,
    );

    await logRepo.insertLog(
      InvoiceLog(
        clientId: clientId,
        clientName: item.client.name,
        phoneNumber: item.client.phoneNumber,
        amount: amount,
        date: date,
        status: status,
        sentAt: result.success ? date : null,
        failureReason: result.success ? null : result.errorMessage,
      ),
    );
  }
}

final sendOrchestratorProvider =
    NotifierProvider<SendOrchestratorNotifier, SendProgress>(
  SendOrchestratorNotifier.new,
);
