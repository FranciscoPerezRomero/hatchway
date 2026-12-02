import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda la API key en el almacén seguro del sistema (DPAPI en Windows,
/// libsecret en Linux) — nunca compilada en el binario, que se puede
/// descompilar. [current] se mantiene en memoria para que el interceptor de
/// Dio la lea de forma síncrona en cada request.
class ApiKeyStore {
  ApiKeyStore._();

  static const _storage = FlutterSecureStorage();
  static const _storageKey = 'hatchway_api_key';

  static String? current;

  static Future<void> load() async {
    current = await _storage.read(key: _storageKey);
  }

  static Future<void> save(String value) async {
    current = value;
    await _storage.write(key: _storageKey, value: value);
  }

  static Future<void> clear() async {
    current = null;
    await _storage.delete(key: _storageKey);
  }
}
