import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/invoice_log.dart';
import 'core_providers.dart';

/// Preset ranges shown as filter chips on the History screen.
enum HistoryRangeFilter { today, thisWeek, custom, all }

class HistoryFilterState {
  final HistoryRangeFilter rangeFilter;
  final DateTime? customStart;
  final DateTime? customEnd;
  final String searchQuery;

  const HistoryFilterState({
    this.rangeFilter = HistoryRangeFilter.all,
    this.customStart,
    this.customEnd,
    this.searchQuery = '',
  });

  HistoryFilterState copyWith({
    HistoryRangeFilter? rangeFilter,
    DateTime? customStart,
    DateTime? customEnd,
    String? searchQuery,
  }) {
    return HistoryFilterState(
      rangeFilter: rangeFilter ?? this.rangeFilter,
      customStart: customStart ?? this.customStart,
      customEnd: customEnd ?? this.customEnd,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  /// Resolves the current filter selection into concrete start/end dates
  /// for the repository query. Returns nulls for "all time".
  (DateTime?, DateTime?) resolveDateRange() {
    final now = DateTime.now();
    switch (rangeFilter) {
      case HistoryRangeFilter.today:
        return (DateTime(now.year, now.month, now.day), now);
      case HistoryRangeFilter.thisWeek:
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        return (
          DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day),
          now,
        );
      case HistoryRangeFilter.custom:
        return (customStart, customEnd);
      case HistoryRangeFilter.all:
        return (null, null);
    }
  }
}

final historyFilterProvider =
    StateProvider<HistoryFilterState>((ref) => const HistoryFilterState());

/// Re-queries SQLite whenever the filter state changes. Using a
/// `FutureProvider` (rather than loading everything into memory once)
/// keeps this efficient even with a large history table, since filtering
/// happens in SQL via indexed columns.
final filteredHistoryProvider = FutureProvider<List<InvoiceLog>>((ref) async {
  final filter = ref.watch(historyFilterProvider);
  final repo = ref.read(invoiceLogRepositoryProvider);
  final (start, end) = filter.resolveDateRange();

  return repo.getFilteredLogs(
    startDate: start,
    endDate: end,
    searchQuery: filter.searchQuery,
  );
});
