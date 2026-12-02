import 'package:dio/dio.dart';
import '../services/api_key_store.dart';
import '../services/connection_gate.dart';
import 'api_config.dart';

Dio buildDio() {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      // Los uploads de imágenes reales pueden tardar más que el resto de
      // llamadas — límite generoso para no confundir un upload lento con
      // un error de red.
      sendTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final key = ApiKeyStore.current;
        if (key != null) options.headers['X-API-Key'] = key;
        handler.next(options);
      },
      onError: (error, handler) {
        if (error.response?.statusCode == 401) {
          // No esperamos el diálogo aquí — solo lo disparamos; el request
          // que falló sigue fallando (el usuario reintenta la acción
          // después de guardar la llave correcta).
          ConnectionGate.promptIfNeeded();
        }
        handler.next(error);
      },
    ),
  );

  return dio;
}
