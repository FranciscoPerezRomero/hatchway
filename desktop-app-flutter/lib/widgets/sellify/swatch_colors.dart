import 'package:flutter/material.dart';

/// Bases de mezcla para sugerir `color_secundario` (fondo de la tarjeta) sin
/// pedirle al usuario que escriba un hex — ver SELLITO_HATCHWAY.md sección 6.6.
const kCartulinaClaraBase = '#EFE4D0';
const kCartulinaOscuraBase = '#1B120A';
const kKraft = '#CFA877';
const kCrema = '#F8F5F0';

/// `#RRGGBB` -> Color, o null si no es un hex válido de 6 dígitos.
Color? parseHex(String hex) {
  final limpio = hex.trim().replaceFirst('#', '');
  if (limpio.length != 6) return null;
  final valor = int.tryParse(limpio, radix: 16);
  return valor == null ? null : Color(0xFF000000 | valor);
}

({int r, int g, int b})? _rgb(String hex) {
  final limpio = hex.trim().replaceFirst('#', '');
  if (limpio.length != 6) return null;
  final valor = int.tryParse(limpio, radix: 16);
  if (valor == null) return null;
  return (r: (valor >> 16) & 0xFF, g: (valor >> 8) & 0xFF, b: valor & 0xFF);
}

/// Mezcla `primarioHex` sobre `baseHex` en la proporción `proporcion` (0–1),
/// canal por canal: `canal = proporcion·primario + (1−proporcion)·base`,
/// redondeado. Verificado contra el ejemplo de SELLITO_HATCHWAY.md:
/// `mixHex('#6D3FC0', kCartulinaClaraBase, 0.28) == '#CBB6CC'` y, con
/// `kCartulinaOscuraBase` y `0.62`, `'#4E2E7B'`.
String mixHex(String primarioHex, String baseHex, double proporcion) {
  final primario = _rgb(primarioHex);
  final base = _rgb(baseHex);
  if (primario == null || base == null) return baseHex;

  int canal(int p, int b) => (proporcion * p + (1 - proporcion) * b).round().clamp(0, 255);

  final r = canal(primario.r, base.r);
  final g = canal(primario.g, base.g);
  final b = canal(primario.b, base.b);
  return '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}'.toUpperCase();
}
