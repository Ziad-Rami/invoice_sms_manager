export '../models/invoice_log.dart' show InvoiceStatus;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/invoice_log.dart';
import '../models/send_queue_item.dart';
import 'client_provider.dart';

/// Drives both the Home screen (client selection + amount entry) and the
/// Send Status screen (live per-client progress) from one source of
/// truth. Keeping them in the same notifier means the "Resend" action on
/// the status screen can reuse the exact same send pipeline as the
/// initial batch send, instead of duplicating logic.
class SendQueueNotifier extends Notifier<List<SendQueueItem>> {
  @override
  List<SendQueueItem> build() {
    // Rebuilds the queue whenever the underlying client list changes,
    // preserving any selection/amount the user already entered for
    // clients that still exist. `state` cannot be read before it has an
    // initial value, so on the very first build we start from an empty
    // "previous" map — there's nothing to preserve yet anyway.
    final clients = ref.watch(clientListProvider).valueOrNull ?? [];

    Map<int?, SendQueueItem> previous = const {};
    try {
      previous = {for (final item in state) item.client.id: item};
    } catch (_) {
      // First build: state isn't initialized yet. Safe to ignore.
    }

    return clients.map((client) {
      final existing = previous[client.id];
      return existing?.copyWith(client: client) ??
          SendQueueItem(client: client);
    }).toList();
  }

  void toggleSelection(int clientId, bool isSelected) {
    state = [
      for (final item in state)
        if (item.client.id == clientId)
          item.copyWith(isSelected: isSelected)
        else
          item,
    ];
  }

  void updateAmount(int clientId, String amountText) {
    state = [
      for (final item in state)
        if (item.client.id == clientId)
          item.copyWith(amountText: amountText)
        else
          item,
    ];
  }

  void selectAll(bool select) {
    state = [for (final item in state) item.copyWith(isSelected: select)];
  }

  /// Clients that are selected AND have a valid amount typed in — i.e.
  /// what will actually be sent when the button is pressed.
  List<SendQueueItem> get readyItems =>
      state.where((i) => i.isReadyToSend).toList();

  double get totalAmountToday =>
      readyItems.fold(0.0, (sum, i) => sum + (i.parsedAmount ?? 0));

  int get selectedCount => state.where((i) => i.isSelected).length;

  /// Marks the send-status for a single client, used by the sender
  /// pipeline to update the UI in real time as each SMS completes.
  void updateSendStatus(
    int clientId,
    InvoiceStatus status, {
    String? failureReason,
  }) {
    state = [
      for (final item in state)
        if (item.client.id == clientId)
          item.copyWith(
            sendStatus: status,
            failureReason: failureReason,
            clearFailureReason: failureReason == null,
          )
        else
          item,
    ];
  }

  /// Resets every item back to pending before starting a fresh batch send,
  /// without losing selection/amount state.
  void resetStatusesToPending() {
    state = [
      for (final item in state)
        item.copyWith(
          sendStatus: InvoiceStatus.pending,
          clearFailureReason: true,
        ),
    ];
  }

  /// Clears all selections/amounts after a successful batch completes, so
  /// the Home screen starts fresh for the next day.
  void clearQueue() {
    state = [
      for (final item in state)
        item.copyWith(
          isSelected: false,
          amountText: '',
          sendStatus: InvoiceStatus.pending,
          clearFailureReason: true,
        ),
    ];
  }
}

final sendQueueProvider =
    NotifierProvider<SendQueueNotifier, List<SendQueueItem>>(
  SendQueueNotifier.new,
);

/// Convenience derived providers so widgets can `ref.watch` just the slice
/// of state they need and avoid rebuilding on unrelated changes.
final readyToSendCountProvider = Provider<int>((ref) {
  return ref.watch(sendQueueProvider).where((i) => i.isReadyToSend).length;
});

final totalAmountTodayProvider = Provider<double>((ref) {
  return ref
      .watch(sendQueueProvider)
      .where((i) => i.isReadyToSend)
      .fold(0.0, (sum, i) => sum + (i.parsedAmount ?? 0));
});

/// True once at least one client is ready to send — gates the "Send
/// Invoices" button's enabled state.
final canSendProvider = Provider<bool>((ref) {
  return ref.watch(readyToSendCountProvider) > 0;
});

// Re-exported so screens only need to import this one file for queue state.
