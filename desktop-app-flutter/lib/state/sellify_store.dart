import 'package:flutter/foundation.dart';
import '../api/sellify_api.dart';
import '../models/sellify_negocio.dart';

class SellifyStore extends ChangeNotifier {
  final SellifyApi _api;
  SellifyStore(this._api);

  List<SellifyNegocio> negocios = [];
  bool loading = false;
  String? error;

  Future<void> fetchNegocios() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      negocios = await _api.getNegocios();
    } catch (_) {
      error = 'No se pudo cargar la lista de negocios de Sellos';
    }
    loading = false;
    notifyListeners();
  }

  /// Vuelve a pedir un solo negocio (con sus pagos) y lo reemplaza en la
  /// lista — se usa tras acciones que cambian su estado (pago, activar…).
  Future<SellifyNegocio?> refreshNegocio(String slug) async {
    try {
      final negocio = await _api.getNegocio(slug);
      negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
      notifyListeners();
      return negocio;
    } catch (_) {
      error = 'No se pudo actualizar el negocio';
      notifyListeners();
      return null;
    }
  }

  /// Lanza el error del backend (slug_ocupado, datos_invalidos, Sellify
  /// mal configurado…) para que la pantalla del asistente lo muestre con
  /// su `codigo` tal cual lo manda Sellify.
  Future<Map<String, dynamic>> crearNegocio(Map<String, dynamic> body) async {
    final resultado = await _api.crearNegocio(body);
    await fetchNegocios();
    return resultado;
  }

  Future<SellifyNegocio> vincularNegocio({required String slug, required int clientId, required double precioMensual}) async {
    final negocio = await _api.vincularNegocio(slug: slug, clientId: clientId, precioMensual: precioMensual);
    negocios = [negocio, ...negocios];
    notifyListeners();
    return negocio;
  }

  Future<SellifyNegocio> actualizarNegocio(String slug, Map<String, dynamic> body) async {
    final negocio = await _api.actualizarNegocio(slug, body);
    negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
    notifyListeners();
    return negocio;
  }

  Future<Map<String, dynamic>> registrarPago(String slug, Map<String, dynamic> body) async {
    final resultado = await _api.registrarPago(slug, body);
    await refreshNegocio(slug);
    return resultado;
  }

  Future<Map<String, dynamic>> sincronizarPago(int paymentId, String slug) async {
    final resultado = await _api.sincronizarPago(paymentId);
    await refreshNegocio(slug);
    return resultado;
  }

  Future<SellifyNegocio> activarNegocio(String slug) => _toggleActivo(slug, activar: true);
  Future<SellifyNegocio> desactivarNegocio(String slug) => _toggleActivo(slug, activar: false);

  Future<SellifyNegocio> _toggleActivo(String slug, {required bool activar}) async {
    final negocio = activar ? await _api.activarNegocio(slug) : await _api.desactivarNegocio(slug);
    negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
    notifyListeners();
    return negocio;
  }

  Future<Map<String, dynamic>> crearUsuario(String slug, {required String email, String rol = 'cajero'}) =>
      _api.crearUsuario(slug, email: email, rol: rol);

  Future<Map<String, dynamic>> resetearPassword(String slug, String email, {String? password}) =>
      _api.resetearPassword(slug, email, password: password);

  Future<List<SellifyUsuario>> listarUsuarios(String slug) => _api.listarUsuarios(slug);

  Future<SellifyUsuario> desactivarUsuario(String slug, String email) => _api.desactivarUsuario(slug, email);

  Future<SellifyUsuario> activarUsuario(String slug, String email) => _api.activarUsuario(slug, email);

  Future<SellifyNegocio> emitirCertificado(String slug) async {
    final negocio = await _api.emitirCertificado(slug);
    negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
    notifyListeners();
    return negocio;
  }

  Future<SellifyNegocio> subirLogo(String slug, String filePath) async {
    final negocio = await _api.subirLogo(slug, filePath);
    negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
    notifyListeners();
    return negocio;
  }

  Future<SellifyNegocio> quitarLogo(String slug) async {
    final negocio = await _api.quitarLogo(slug);
    negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
    notifyListeners();
    return negocio;
  }

  Future<SellifyNegocio> subirSello(String slug, String filePath) async {
    final negocio = await _api.subirSello(slug, filePath);
    negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
    notifyListeners();
    return negocio;
  }

  Future<SellifyNegocio> quitarSello(String slug) async {
    final negocio = await _api.quitarSello(slug);
    negocios = [for (final n in negocios) n.slug == slug ? negocio : n];
    notifyListeners();
    return negocio;
  }

  SellifyNegocio? bySlug(String? slug) {
    if (slug == null) return null;
    for (final n in negocios) {
      if (n.slug == slug) return n;
    }
    return null;
  }
}
