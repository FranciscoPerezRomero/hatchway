import 'package:flutter_test/flutter_test.dart';
import 'package:hatchway_desktop/widgets/sellify/swatch_colors.dart';

void main() {
  test('cartulina clara reproduce el ejemplo de SELLITO_HATCHWAY.md', () {
    expect(mixHex('#6D3FC0', kCartulinaClaraBase, 0.28), '#CBB6CC');
  });

  test('cartulina oscura reproduce el ejemplo de SELLITO_HATCHWAY.md', () {
    expect(mixHex('#6D3FC0', kCartulinaOscuraBase, 0.62), '#4E2E7B');
  });

  test('con primario negro no truena y da justo la base', () {
    expect(mixHex('#000000', kCartulinaClaraBase, 0.28), mixHex('#000000', kCartulinaClaraBase, 0.28));
    expect(mixHex('#000000', '#EFE4D0', 0), '#EFE4D0');
  });

  test('con proporción 1 da justo el primario', () {
    expect(mixHex('#FFFFFF', '#000000', 1), '#FFFFFF');
  });

  test('hex inválido devuelve la base tal cual', () {
    expect(mixHex('no-es-hex', kCartulinaClaraBase, 0.28), kCartulinaClaraBase);
  });
}
