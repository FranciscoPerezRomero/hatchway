import 'package:flutter_test/flutter_test.dart';
import 'package:hatchway_desktop/widgets/sellify/emoji_icon_field.dart';

void main() {
  test('deja un emoji simple sin cambios', () {
    expect(sanitizarEmoji('☕'), '☕');
  });

  test('quita el selector de variación (❤️ copiado con FE0F)', () {
    expect(sanitizarEmoji('❤️'), '❤');
  });

  test('quita el modificador de tono de piel', () {
    expect(sanitizarEmoji('\u{1F44D}\u{1F3FD}'), '\u{1F44D}');
  });

  test('separa un emoji combinado por ZWJ en sus partes sueltas', () {
    expect(sanitizarEmoji('\u{1F468}‍\u{1F469}'), '\u{1F468}\u{1F469}');
  });

  test('recorta a 8 codepoints como máximo', () {
    expect(sanitizarEmoji('123456789'), '12345678');
  });

  test('deja texto normal corto sin tocar', () {
    expect(sanitizarEmoji('VIP'), 'VIP');
  });
}
