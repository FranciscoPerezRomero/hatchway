import 'package:dio/dio.dart';
import '../models/sellify_negocio.dart';

class SellifyApi {
  final Dio _dio;
  SellifyApi(this._dio);

  Future<List<SellifyNegocio>> getNegocios() async {
    final res = await _dio.get('/api/sellify/negocios');
    return (res.data as List).map((e) => SellifyNegocio.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<SellifyNegocio> getNegocio(String slug) async {
    final res = await _dio.get('/api/sellify/negocios/$slug');
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  /// `body` ya debe traer separados los campos locales (`client_id` o
  /// `nuevo_cliente`, `precio_mensual`) de los de Sellify (slug, nombre,
  /// email_dueno, recompensas, horas_entre_sellos, plan, pagado_hasta,
  /// tema, datos_legales) — ver SellosWizardScreen.
  Future<Map<String, dynamic>> crearNegocio(Map<String, dynamic> body) async {
    final res = await _dio.post('/api/sellify/negocios', data: body);
    return res.data as Map<String, dynamic>;
  }

  Future<SellifyNegocio> vincularNegocio({required String slug, required int clientId, required double precioMensual}) async {
    final res = await _dio.post('/api/sellify/negocios/vincular', data: {
      'slug': slug,
      'client_id': clientId,
      'precio_mensual': precioMensual,
    });
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SellifyNegocio> actualizarNegocio(String slug, Map<String, dynamic> body) async {
    final res = await _dio.patch('/api/sellify/negocios/$slug', data: body);
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  /// Devuelve `{payment_id, sincronizado, aviso?}`.
  Future<Map<String, dynamic>> registrarPago(String slug, Map<String, dynamic> body) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/pagos', data: body);
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> sincronizarPago(int paymentId) async {
    final res = await _dio.post('/api/sellify/pagos/$paymentId/sincronizar');
    return res.data as Map<String, dynamic>;
  }

  Future<SellifyNegocio> activarNegocio(String slug) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/activar');
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SellifyNegocio> desactivarNegocio(String slug) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/desactivar');
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  /// Devuelve `{email, rol, password_temporal}` — no se persiste.
  Future<Map<String, dynamic>> crearUsuario(String slug, {required String email, String rol = 'cajero'}) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/usuarios', data: {'email': email, 'rol': rol});
    return res.data as Map<String, dynamic>;
  }

  /// Devuelve `{email, password_temporal, usuario}` (contrato v1.5).
  /// `password` opcional: si se manda, queda fija (`password_temporal`
  /// viene `null`); si no, Sellify genera una temporal.
  Future<Map<String, dynamic>> resetearPassword(String slug, String email, {String? password}) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/usuarios/reset-password', data: {
      'email': email,
      if (password != null && password.isNotEmpty) 'password': password,
    });
    return res.data as Map<String, dynamic>;
  }

  /// Contrato v1.5 — da 404 hasta que Sellify despliegue esa versión.
  Future<List<SellifyUsuario>> listarUsuarios(String slug) async {
    final res = await _dio.get('/api/sellify/negocios/$slug/usuarios');
    return (res.data as List).map((e) => SellifyUsuario.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<SellifyUsuario> desactivarUsuario(String slug, String email) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/usuarios/desactivar', data: {'email': email});
    return SellifyUsuario.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SellifyUsuario> activarUsuario(String slug, String email) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/usuarios/activar', data: {'email': email});
    return SellifyUsuario.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SellifyNegocio> emitirCertificado(String slug) async {
    final res = await _dio.post('/api/sellify/negocios/$slug/certificado');
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  /// `filePath` debe ser PNG, JPG o WebP — la validación real (tipo, 2 MB,
  /// 64 px mínimo) la hacen Hatchway y Sellify; aquí solo se manda tal cual.
  Future<SellifyNegocio> subirLogo(String slug, String filePath) async {
    final form = FormData.fromMap({'archivo': await MultipartFile.fromFile(filePath)});
    final res = await _dio.put('/api/sellify/negocios/$slug/logo', data: form);
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SellifyNegocio> quitarLogo(String slug) async {
    final res = await _dio.delete('/api/sellify/negocios/$slug/logo');
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  /// `filePath` debe ser PNG o WebP (el sello no acepta JPG) — mismo
  /// mecanismo que subirLogo.
  Future<SellifyNegocio> subirSello(String slug, String filePath) async {
    final form = FormData.fromMap({'archivo': await MultipartFile.fromFile(filePath)});
    final res = await _dio.put('/api/sellify/negocios/$slug/sello', data: form);
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SellifyNegocio> quitarSello(String slug) async {
    final res = await _dio.delete('/api/sellify/negocios/$slug/sello');
    return SellifyNegocio.fromJson(res.data as Map<String, dynamic>);
  }
}
