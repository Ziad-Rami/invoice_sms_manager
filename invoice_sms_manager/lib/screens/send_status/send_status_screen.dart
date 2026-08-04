import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/send_queue_item.dart';
import '../../providers/send_orchestrator_provider.dart';
import '../../providers/send_queue_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/status_badge.dart';

/// Screen 2: Real-time Delivery & Retry Status.
///
/// Automatically kicks off the batch send on first frame, shows a live
/// progress bar ("Sending 8 of 15..."), a per-client result list, and a
/// one-click "Resend" action for any failed item.
class SendStatusScreen extends ConsumerStatefulWidget {
  const SendStatusScreen({super.key});

  @override
  ConsumerState<SendStatusScreen> createState() => _SendStatusScreenState();
}

class _SendStatusScreenState extends ConsumerState<SendStatusScreen> {
  @override
  void initState() {
    super.initState();
    // Kick off the send after the first frame so build() isn't blocked and
    // the progress UI is already mounted before sends start completing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sendOrchestratorProvider.notifier).sendBatch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(sendOrchestratorProvider);
    final queue = ref.watch(sendQueueProvider);
    final readyItems = queue.where((i) => i.isReadyToSend).toList();

    final sentCount = readyItems.where((i) => i.sendStatus == InvoiceStatus.sent).length;
    final failedCount = readyItems.where((i) => i.sendStatus == InvoiceStatus.failed).length;

    return PopScope(
      canPop: !progress.isRunning,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sending Invoices'),
          automaticallyImplyLeading: !progress.isRunning,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: _ProgressHeader(
                progress: progress,
                sentCount: sentCount,
                failedCount: failedCount,
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: readyItems.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = readyItems[index];
                  return _StatusRow(item: item);
                },
              ),
            ),
            if (!progress.isRunning)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Done'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  final SendProgress progress;
  final int sentCount;
  final int failedCount;

  const _ProgressHeader({
    required this.progress,
    required this.sentCount,
    required this.failedCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            progress.isRunning
                ? 'Sending ${progress.completed} of ${progress.total}...'
                : 'Completed ${progress.completed} of ${progress.total}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress.total == 0 ? 0 : progress.fraction,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: const AlwaysStoppedAnimation(AppTheme.primary),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _CountChip(color: AppTheme.success, label: 'Sent', count: sentCount),
              const SizedBox(width: 10),
              _CountChip(color: AppTheme.danger, label: 'Failed', count: failedCount),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  final Color color;
  final String label;
  final int count;

  const _CountChip({required this.color, required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12.5),
      ),
    );
  }
}

class _StatusRow extends ConsumerWidget {
  final SendQueueItem item;

  const _StatusRow({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFailed = item.sendStatus == InvoiceStatus.failed;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.client.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  item.client.phoneNumber,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                ),
                if (isFailed && item.failureReason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      item.failureReason!,
                      style: const TextStyle(color: AppTheme.danger, fontSize: 11.5),
                    ),
                  ),
              ],
            ),
          ),
          StatusBadge(status: item.sendStatus),
          if (isFailed) ...[
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.refresh, size: 20),
              tooltip: 'Resend',
              onPressed: () {
                final clientId = item.client.id;
                if (clientId != null) {
                  ref.read(sendOrchestratorProvider.notifier).retrySingle(clientId);
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
