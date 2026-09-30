import 'package:flutter/foundation.dart';
import '../api/client_api.dart';
import '../models/client.dart';

class ClientStore extends ChangeNotifier {
  final ClientApi _api;
  ClientStore(this._api);

  List<Client> clients = [];
  bool loading = false;
  String? error;

  Future<void> fetchClients({String? search}) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      clients = await _api.getClients(search: search);
    } catch (_) {
      error = 'Error al cargar clientes';
    }
    loading = false;
    notifyListeners();
  }

  Future<Client?> createClient(Map<String, dynamic> data) async {
    try {
      final created = await _api.createClient(data);
      clients = [created, ...clients];
      notifyListeners();
      return created;
    } catch (_) {
      error = 'Error al crear el cliente';
      notifyListeners();
      return null;
    }
  }

  Future<void> updateClient(int id, Map<String, dynamic> data) async {
    try {
      final updated = await _api.updateClient(id, data);
      clients = [for (final c in clients) c.id == id ? updated : c];
    } catch (_) {
      error = 'Error al actualizar el cliente';
    }
    notifyListeners();
  }

  Future<void> deleteClient(int id) async {
    try {
      await _api.deleteClient(id);
      clients = clients.where((c) => c.id != id).toList();
    } catch (_) {
      error = 'Error al eliminar el cliente';
    }
    notifyListeners();
  }

  Client? byId(int? id) {
    if (id == null) return null;
    for (final c in clients) {
      if (c.id == id) return c;
    }
    return null;
  }
}
