/// URL base de la API — se pasa en build/run con
/// --dart-define=API_URL=https://api.plicdreft.com (igual que VITE_API_URL
/// en la versión Electron). Sin valor por defecto en producción para evitar
/// apuntar accidentalmente a un dominio equivocado; en dev cae a localhost.
/// Vive en su propio archivo (no en api_client.dart) para que el diálogo de
/// Conexión pueda usarla sin crear un import circular con el interceptor.
const String apiBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8000',
);
