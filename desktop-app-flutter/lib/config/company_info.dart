/// Datos de la empresa usados en documentos generados (PDF de cotización).
/// `phone`/`website` vacíos simplemente se omiten al renderizar.
class CompanyInfo {
  CompanyInfo._();

  static const name = 'Plicdreft';
  static const tagline = 'Desarrollo de software a medida';
  static const email = 'plicdreft@gmail.com';
  static const phone = '';
  static const website = '';

  /// Deja caer un archivo aquí (assets/branding/logo.png) para que el PDF
  /// lo use automáticamente — sin tocar código. Se declaró en pubspec.yaml.
  static const logoAssetPath = 'assets/branding/logo.png';

  static const quoteValidityDays = 15;
}
