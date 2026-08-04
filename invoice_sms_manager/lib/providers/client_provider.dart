import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/client.dart';
import 'core_providers.dart';

/// Holds the full client list loaded from SQLite. `AsyncNotifier` gives us
/// built-in loading/error states for free, which the Home and Client
/// Management screens both consume.
class ClientListNotifier extends AsyncNotifier<List<Client>> {
  @override
  Future<List<Client>> build() async {
    final repo = ref.read(clientRepositoryProvider);
    return repo.getAllClients();
  }

  Future<void> addClient(Client client) async {
    final repo = ref.read(clientRepositoryProvider);
    await repo.insertClient(client);
    await _refresh();
  }

  Future<void> updateClient(Client client) async {
    final repo = ref.read(clientRepositoryProvider);
    await repo.updateClient(client);
    await _refresh();
  }

  Future<void> deleteClient(int id) async {
    final repo = ref.read(clientRepositoryProvider);
    await repo.deleteClient(id);
    await _refresh();
  }

  Future<void> _refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => ref.read(clientRepositoryProvider).getAllClients(),
    );
  }
}

final clientListProvider =
    AsyncNotifierProvider<ClientListNotifier, List<Client>>(
  ClientListNotifier.new,
);

/// Simple text-based filter state driven by the Home screen's search bar.
final clientSearchQueryProvider = StateProvider<String>((ref) => '');

/// Derived provider: clients filtered by [clientSearchQueryProvider],
/// matching name OR phone number, case-insensitive. Kept separate from the
/// raw list so widgets that just need "all clients" (e.g. Client
/// Management screen) aren't forced to depend on search state.
final filteredClientsProvider = Provider<List<Client>>((ref) {
  final query = ref.watch(clientSearchQueryProvider).trim().toLowerCase();
  final clientsAsync = ref.watch(clientListProvider);

  return clientsAsync.when(
    data: (clients) {
      if (query.isEmpty) return clients;
      return clients.where((c) {
        return c.name.toLowerCase().contains(query) ||
            c.phoneNumber.toLowerCase().contains(query);
      }).toList();
    },
    loading: () => const [],
    error: (_, __) => const [],
  );
});
