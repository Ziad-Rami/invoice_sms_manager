import 'client.dart';
import 'invoice_log.dart';

/// Transient, in-memory representation of one client's invoice for
/// *today's* batch — before it is persisted as an [InvoiceLog].
///
/// This lives only in Riverpod state (never written to SQLite as-is). Once
/// "Send Invoices" runs, each [SendQueueItem] becomes one [InvoiceLog] row.
class SendQueueItem {
  final Client client;
  final bool isSelected;

  /// Raw text currently in the amount TextField for this client. Kept as a
  /// String (not double) so the UI can hold invalid/partial input without
  /// losing it, and validation happens explicitly before sending.
  final String amountText;

  /// Current delivery status for the *active* send run. Resets to
  /// [InvoiceStatus.pending] each time a new batch starts.
  final InvoiceStatus sendStatus;

  final String? failureReason;

  const SendQueueItem({
    required this.client,
    this.isSelected = false,
    this.amountText = '',
    this.sendStatus = InvoiceStatus.pending,
    this.failureReason,
  });

  double? get parsedAmount => double.tryParse(amountText.trim());

  /// A client is only "ready to send" if selected AND has a valid,
  /// positive amount typed in.
  bool get isReadyToSend =>
      isSelected && parsedAmount != null && parsedAmount! > 0;

  SendQueueItem copyWith({
    Client? client,
    bool? isSelected,
    String? amountText,
    InvoiceStatus? sendStatus,
    String? failureReason,
    bool clearFailureReason = false,
  }) {
    return SendQueueItem(
      client: client ?? this.client,
      isSelected: isSelected ?? this.isSelected,
      amountText: amountText ?? this.amountText,
      sendStatus: sendStatus ?? this.sendStatus,
      failureReason:
          clearFailureReason ? null : (failureReason ?? this.failureReason),
    );
  }
}
