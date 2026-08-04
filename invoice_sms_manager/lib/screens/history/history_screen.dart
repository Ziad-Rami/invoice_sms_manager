import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/invoice_log.dart';
import '../../providers/history_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/status_badge.dart';

/// Screen 3: Invoice & Message History Log.
///
/// Filterable by preset range (Today / This Week / Custom / All) and by
/// client-name search. Each row shows client, amount, timestamp, status,
/// with a re-send affordance for failed entries.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: now.subtract(const Duration(days: 7)),
        end: now,
      ),
    );
    if (range == null) return;

    ref.read(historyFilterProvider.notifier).state = ref
        .read(historyFilterProvider)
        .copyWith(
          rangeFilter: HistoryRangeFilter.custom,
          customStart: range.start,
          customEnd: range.end,
        );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(historyFilterProvider);
    final logsAsync = ref.watch(filteredHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Invoice History')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search by client name',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
              onChanged: (value) {
                ref.read(historyFilterProvider.notifier).state =
                    filter.copyWith(searchQuery: value);
              },
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: 'All',
                  selected: filter.rangeFilter == HistoryRangeFilter.all,
                  onTap: () => ref.read(historyFilterProvider.notifier).state =
                      filter.copyWith(rangeFilter: HistoryRangeFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Today',
                  selected: filter.rangeFilter == HistoryRangeFilter.today,
                  onTap: () => ref.read(historyFilterProvider.notifier).state =
                      filter.copyWith(rangeFilter: HistoryRangeFilter.today),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'This Week',
                  selected: filter.rangeFilter == HistoryRangeFilter.thisWeek,
                  onTap: () => ref.read(historyFilterProvider.notifier).state =
                      filter.copyWith(rangeFilter: HistoryRangeFilter.thisWeek),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: filter.rangeFilter == HistoryRangeFilter.custom
                      ? '${Formatters.shortDate(filter.customStart!)} - ${Formatters.shortDate(filter.customEnd!)}'
                      : 'Custom Range',
                  selected: filter.rangeFilter == HistoryRangeFilter.custom,
                  onTap: _pickCustomRange,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: logsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Failed to load history: $err')),
              data: (logs) {
                if (logs.isEmpty) {
                  return const Center(child: Text('No invoice records found.'));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: logs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _HistoryTile(log: logs[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primary.withValues(alpha: 0.15),
      labelStyle: TextStyle(
        color: selected ? AppTheme.primary : Colors.black87,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      side: BorderSide(color: selected ? AppTheme.primary : Colors.grey.shade300),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final InvoiceLog log;

  const _HistoryTile({required this.log});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(log.clientName, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  Formatters.dateTime(log.sentAt ?? log.date),
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Formatters.currency(log.amount),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              const SizedBox(height: 4),
              StatusBadge(status: log.status),
            ],
          ),
        ],
      ),
    );
  }
}
