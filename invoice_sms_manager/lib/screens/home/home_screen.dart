import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../models/send_queue_item.dart';
import '../../providers/client_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/send_queue_provider.dart';
import '../../widgets/client_selection_tile.dart';
import '../../widgets/summary_card.dart';
import '../clients/client_management_screen.dart';
import '../history/history_screen.dart';
import '../send_status/send_status_screen.dart';
import '../settings/settings_screen.dart';

/// Screen 1: Home & Daily Input Dashboard.
///
/// Shows the live analytics summary card, a searchable/selectable client
/// list with inline amount entry, and the "Send Invoices" action that
/// navigates to the Send Status screen once permissions are confirmed.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onSendPressed() async {
    final smsService = ref.read(smsServiceProvider);
    final hasPerms = await smsService.hasPermissions();

    if (!hasPerms) {
      final granted = await smsService.requestPermissions();
      if (!granted) {
        final isPermanent = await smsService.isPermanentlyDenied();
        if (!mounted) return;
        _showPermissionDialog(isPermanent: isPermanent);
        return;
      }
    }

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SendStatusScreen()),
    );
  }

  void _showPermissionDialog({required bool isPermanent}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('SMS Permission Required'),
        content: Text(
          isPermanent
              ? 'SMS permission was denied. Please enable it manually in app settings to send invoices.'
              : 'This app needs SMS permission to send invoice messages to your clients.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (isPermanent) {
                await openAppSettings();
              }
            },
            child: Text(isPermanent ? 'Open Settings' : 'OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clientsAsync = ref.watch(clientListProvider);
    final queue = ref.watch(sendQueueProvider);
    final totalAmount = ref.watch(totalAmountTodayProvider);
    final selectedCount = ref.watch(readyToSendCountProvider);
    final canSend = ref.watch(canSendProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice SMS Manager'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'History',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.group_outlined),
            tooltip: 'Manage Clients',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ClientManagementScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings & Backup',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: clientsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Failed to load clients: $err')),
        data: (clients) {
          if (clients.isEmpty) {
            return _EmptyClientsView(
              onAddClient: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ClientManagementScreen()),
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SummaryCard(
                  totalAmount: totalAmount,
                  selectedCount: selectedCount,
                  totalClients: clients.length,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name or phone number',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              ref.read(clientSearchQueryProvider.notifier).state = '';
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) =>
                      ref.read(clientSearchQueryProvider.notifier).state = value,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: _buildClientList(queue)),
              _buildSendBar(canSend, selectedCount),
            ],
          );
        },
      ),
    );
  }

  Widget _buildClientList(List<SendQueueItem> queue) {
    final searchQuery = ref.watch(clientSearchQueryProvider).trim().toLowerCase();
    final visibleQueue = searchQuery.isEmpty
        ? queue
        : queue.where((item) {
            return item.client.name.toLowerCase().contains(searchQuery) ||
                item.client.phoneNumber.toLowerCase().contains(searchQuery);
          }).toList();

    if (visibleQueue.isEmpty) {
      return const Center(child: Text('No clients match your search.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      itemCount: visibleQueue.length,
      itemBuilder: (context, index) {
        final item = visibleQueue[index];
        return ClientSelectionTile(
          item: item,
          onSelectionChanged: (selected) => ref
              .read(sendQueueProvider.notifier)
              .toggleSelection(item.client.id!, selected),
          onAmountChanged: (text) => ref
              .read(sendQueueProvider.notifier)
              .updateAmount(item.client.id!, text),
        );
      },
    );
  }

  Widget _buildSendBar(bool canSend, int selectedCount) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: canSend ? _onSendPressed : null,
            icon: const Icon(Icons.send_rounded),
            label: Text(
              canSend
                  ? 'Send Invoices ($selectedCount)'
                  : 'Select clients & enter amounts',
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyClientsView extends StatelessWidget {
  final VoidCallback onAddClient;

  const _EmptyClientsView({required this.onAddClient});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'No clients yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Add your first client to start sending daily invoices.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAddClient,
              icon: const Icon(Icons.add),
              label: const Text('Add Client'),
            ),
          ],
        ),
      ),
    );
  }
}
