import 'package:flutter/foundation.dart';
import '../api/payment_api.dart';
import '../models/payment.dart';

/// A diferencia de Quote/Project, los pagos son su propia tabla y persisten
/// de inmediato por acción (crear/editar/borrar) — no hay "borrador hasta
/// guardar" porque cada fila ya tiene su propio id desde que se crea.
class PaymentStore extends ChangeNotifier {
  final PaymentApi _api;
  PaymentStore(this._api);

  List<Payment> payments = [];
  bool loading = false;
  String? error;

  Future<void> fetchPayments() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      payments = await _api.getPayments();
    } catch (_) {
      error = 'Error al cargar pagos';
    }
    loading = false;
    notifyListeners();
  }

  List<Payment> forClient(int clientId) => payments.where((p) => p.clientId == clientId).toList();
  List<Payment> forProject(int projectId) => payments.where((p) => p.projectId == projectId).toList();

  Future<void> createPayment(Map<String, dynamic> data) async {
    try {
      final created = await _api.createPayment(data);
      payments = [created, ...payments];
    } catch (_) {
      error = 'Error al crear el pago';
    }
    notifyListeners();
  }

  Future<void> updatePayment(int id, Map<String, dynamic> data) async {
    try {
      final updated = await _api.updatePayment(id, data);
      payments = [for (final p in payments) p.id == id ? updated : p];
    } catch (_) {
      error = 'Error al actualizar el pago';
    }
    notifyListeners();
  }

  Future<void> deletePayment(int id) async {
    try {
      await _api.deletePayment(id);
      payments = payments.where((p) => p.id != id).toList();
    } catch (_) {
      error = 'Error al eliminar el pago';
    }
    notifyListeners();
  }
}
