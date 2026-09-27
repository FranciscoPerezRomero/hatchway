import 'package:flutter/foundation.dart';
import '../api/price_catalog_api.dart';
import '../models/price_catalog_item.dart';

class PriceCatalogStore extends ChangeNotifier {
  final PriceCatalogApi _api;
  PriceCatalogStore(this._api);

  List<PriceCatalogItem> items = [];
  bool loading = false;
  String? error;

  Future<void> fetchItems() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      items = await _api.getItems();
    } catch (_) {
      error = 'Error al cargar el catálogo';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> createItem(Map<String, dynamic> data) async {
    try {
      final created = await _api.createItem(data);
      items = [...items, created];
      notifyListeners();
    } catch (_) {
      error = 'Error al crear el ítem';
      notifyListeners();
    }
  }

  Future<void> updateItem(int id, Map<String, dynamic> data) async {
    try {
      final updated = await _api.updateItem(id, data);
      items = [for (final i in items) i.id == id ? updated : i];
      notifyListeners();
    } catch (_) {
      error = 'Error al actualizar el ítem';
      notifyListeners();
    }
  }

  Future<void> deleteItem(int id) async {
    try {
      await _api.deleteItem(id);
      items = items.where((i) => i.id != id).toList();
      notifyListeners();
    } catch (_) {
      error = 'Error al eliminar el ítem';
      notifyListeners();
    }
  }
}
