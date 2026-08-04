import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/client_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/history_provider.dart';
import '../../theme/app_theme.dart';

/// Screen 4: Data Management & Backup.
///
/// Export the full local database (clients + history) to JSON for backup,
/// export just the history as CSV for spreadsheet use, and restore from a
/// previously exported JSON file (destructive — wipes current local data
/// first, confirmed before proceeding).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isBusy = false;

  Future<void> _runAction(Future<void> Function() action, {String? successMessage}) async {
    setState(() => _isBusy = true);
    try {
      await action();
      if (mounted && successMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _exportJson() async {
    final backupService = ref.read(backupServiceProvider);
    await _runAction(
      () => backupService.exportToJson(),
      successMessage: 'Backup exported and ready to share.',
    );
  }

  Future<void> _exportCsv() async {
    final backupService = ref.read(backupServiceProvider);
    await _runAction(
      () => backupService.exportHistoryToCsv(),
      successMessage: 'History CSV exported and ready to share.',
    );
  }

  Future<void> _restoreBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Backup?'),
        content: const Text(
          'This will replace ALL current clients and invoice history with '
          'the contents of the backup file you select. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final backupService = ref.read(backupServiceProvider);
    await _runAction(() async {
      final result = await backupService.restoreFromJson();
      if (result != null) {
        // Refresh dependent providers so the UI reflects restored data.
        ref.invalidate(clientListProvider);
        ref.invalidate(filteredHistoryProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Restored ${result.clients} clients and ${result.logs} invoice records.',
              ),
            ),
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Backup')),
      body: AbsorbPointer(
        absorbing: _isBusy,
        child: Opacity(
          opacity: _isBusy ? 0.6 : 1,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionLabel('Backup'),
              _ActionTile(
                icon: Icons.upload_file_outlined,
                title: 'Export Full Backup (JSON)',
                subtitle: 'Clients + invoice history, shareable via any app',
                onTap: _exportJson,
              ),
              const SizedBox(height: 8),
              _ActionTile(
                icon: Icons.table_chart_outlined,
                title: 'Export History (CSV)',
                subtitle: 'Spreadsheet-friendly invoice log export',
                onTap: _exportCsv,
              ),
              const SizedBox(height: 20),
              _SectionLabel('Restore'),
              _ActionTile(
                icon: Icons.download_outlined,
                title: 'Restore from Backup',
                subtitle: 'Replaces current data with a JSON backup file',
                onTap: _restoreBackup,
                destructive: true,
              ),
              if (_isBusy)
                const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.grey.shade600,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool destructive;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppTheme.danger : AppTheme.primary;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
