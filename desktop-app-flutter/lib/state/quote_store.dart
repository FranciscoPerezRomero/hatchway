import 'package:flutter/foundation.dart';
import '../api/quote_api.dart';
import '../models/project.dart';
import '../models/quote.dart';

class QuoteStore extends ChangeNotifier {
  final QuoteApi _api;
  QuoteStore(this._api);

  List<Quote> quotes = [];
  bool loading = false;
  String? error;

  Future<void> fetchQuotes() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      quotes = await _api.getQuotes();
    } catch (_) {
      error = 'Error al cargar cotizaciones';
    }
    loading = false;
    notifyListeners();
  }

  Future<Quote?> createQuote(Map<String, dynamic> data) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final created = await _api.createQuote(data);
      quotes = [created, ...quotes];
      loading = false;
      notifyListeners();
      return created;
    } catch (_) {
      error = 'Error al crear la cotización';
      loading = false;
      notifyListeners();
      return null;
    }
  }

  Future<void> updateQuote(int id, Map<String, dynamic> data) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final updated = await _api.updateQuote(id, data);
      quotes = [for (final q in quotes) q.id == id ? updated : q];
    } catch (_) {
      error = 'Error al actualizar la cotización';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> deleteQuote(int id) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _api.deleteQuote(id);
      quotes = quotes.where((q) => q.id != id).toList();
    } catch (_) {
      error = 'Error al eliminar la cotización';
    }
    loading = false;
    notifyListeners();
  }

  /// Devuelve el proyecto creado si la conversión tiene éxito.
  Future<Project?> convertQuote(int id) async {
    try {
      final (updatedQuote, project) = await _api.convertQuote(id);
      quotes = [for (final q in quotes) q.id == id ? updatedQuote : q];
      notifyListeners();
      return project;
    } catch (_) {
      error = 'Error al convertir la cotización';
      notifyListeners();
      return null;
    }
  }
}
