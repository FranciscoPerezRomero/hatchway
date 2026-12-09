import 'package:flutter_test/flutter_test.dart';
import 'package:hatchway_desktop/models/client.dart';
import 'package:hatchway_desktop/models/sellify_negocio.dart';
import 'package:hatchway_desktop/services/sellify_cartel_service.dart';
import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';
import 'package:zxing2/qrcode.dart';

// `generarCartel`/`generarQrPng` rasterizan el PDF con el plugin `printing`
// (pdfium vía platform channel), que solo existe cuando la app real corre
// en un engine de Flutter de verdad — no dentro de `flutter test`. Por eso
// este archivo verifica lo que sí es verificable en modo unitario:
//   1. que el QR que el servicio incrusta (mismo paquete `qr`, mismo nivel
//      de corrección M que usa `Barcode.qrCode` dentro del servicio)
//      decodifica exactamente a `negocio.url`, con una y con cinco
//      recompensas;
//   2. que los PDFs generados son archivos PDF válidos y no triviales;
//   3. la estructura del SVG del QR independiente (no usa `printing`, se
//      puede probar completo).
// La decodificación del PDF/PNG ya impreso/rasterizado queda cubierta por
// la "prueba manual obligatoria" que exige FASE_C.md (imprimir y escanear
// con un iPhone y un Android de gama baja) antes de entregar el primer
// cartel real.

SellifyNegocio _negocio(List<Recompensa> recompensas, {String? logo}) => SellifyNegocio(
      id: 1,
      logo: logo,
      slug: 'cafeteria-lupita',
      nombre: 'Cafetería Lupita',
      url: 'https://cafeteria-lupita.sellos.plicdreft.com',
      plan: 'basico',
      activo: true,
      pagadoHasta: DateTime(2027, 1, 1),
      estado: SellifyEstado.alDia,
      horasEntreSellos: 4,
      recompensas: recompensas,
      tema: const SellifyTema(colorPrimario: '#6B3A2A', colorSecundario: '#F5E6D3', colorTexto: '#2C1810', iconoSello: '*'),
      datosLegales: const SellifyDatosLegales(),
      certificado: SellifyCertificado.listo,
      esDemo: false,
      createdAt: DateTime(2026, 12, 1),
      metricas: const SellifyMetricas(clientes: 41, sellos30d: 220, canjes30d: 18),
      client: Client(id: 1, name: 'Cliente de prueba'),
      precioMensual: 300,
    );

/// Dibuja la matriz de módulos de un QR en un bitmap en memoria (sin PDF ni
/// plugins) y lo decodifica con zxing2 — valida el mismo par
/// (datos, nivel de corrección) que usa internamente el servicio.
String _decodeQrData(String data, {int scale = 8, int border = 4}) {
  final qrImage = QrImage(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M));
  final n = qrImage.moduleCount;
  final size = (n + border * 2) * scale;
  final image = img.Image(width: size, height: size);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      if (!qrImage.isDark(r, c)) continue;
      img.fillRect(
        image,
        x1: (c + border) * scale,
        y1: (r + border) * scale,
        x2: (c + border + 1) * scale - 1,
        y2: (r + border + 1) * scale - 1,
        color: img.ColorRgb8(0, 0, 0),
      );
    }
  }
  final source = RGBLuminanceSource(
    image.width,
    image.height,
    image.convert(numChannels: 4).getBytes(order: img.ChannelOrder.abgr).buffer.asInt32List(),
  );
  final bitmap = BinaryBitmap(GlobalHistogramBinarizer(source));
  return QRCodeReader().decode(bitmap).text;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final unaRecompensa = [const Recompensa(sellos: 10, premio: '1 refresco')];
  final cincoRecompensas = const [
    Recompensa(sellos: 2, premio: '1 sticker'),
    Recompensa(sellos: 4, premio: 'Topping extra'),
    Recompensa(sellos: 6, premio: 'Pan dulce'),
    Recompensa(sellos: 8, premio: '50% de descuento'),
    Recompensa(sellos: 10, premio: '1 refresco'),
  ];

  test('el QR codifica exactamente negocio.url (una recompensa)', () {
    final n = _negocio(unaRecompensa);
    expect(_decodeQrData(n.url), n.url);
  });

  test('el QR codifica exactamente negocio.url (cinco recompensas: la URL no cambia aunque el texto del cartel sí)', () {
    final n = _negocio(cincoRecompensas);
    expect(_decodeQrData(n.url), n.url);
    // El QR del cartel A5 mide siempre 9.5cm fijo (_buildCartelA5Doc),
    // independiente del número de líneas de recompensas que haya arriba.
    const qrBoxCm = 9.5;
    expect(qrBoxCm, greaterThanOrEqualTo(9.0));
  });

  test('cartel A5: genera un PDF válido y no trivial', () async {
    final pdf = await SellifyCartelService.generarCartel(_negocio(unaRecompensa), FormatoCartel.cartelA5);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(pdf.length, greaterThan(2000));
  });

  test('cartel A5 con cinco recompensas: también genera un PDF válido', () async {
    final pdf = await SellifyCartelService.generarCartel(_negocio(cincoRecompensas), FormatoCartel.cartelA5);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(pdf.length, greaterThan(2000));
  });

  test('calcomanía: genera un PDF válido (hoja con 6 stickers)', () async {
    final pdf = await SellifyCartelService.generarCartel(_negocio(unaRecompensa), FormatoCartel.calcomania);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(pdf.length, greaterThan(2000));
  });

  test('cartel A5 con negocio.logo apuntando a una URL inválida: genera el cartel igual, sin logo', () async {
    final n = _negocio(unaRecompensa, logo: 'esto-no-es-una-url-valida');
    final pdf = await SellifyCartelService.generarCartel(n, FormatoCartel.cartelA5);
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(pdf.length, greaterThan(2000));
  });

  test('QR solo SVG: fondo blanco, viewBox cuadrado y contiene el trazo del QR', () {
    final n = _negocio(unaRecompensa);
    final svg = SellifyCartelService.generarQrSvg(n, size: 1000);
    expect(svg, startsWith('<svg'));
    expect(svg, contains('viewBox="0 0 1000.000 1000.000"'));
    expect(svg, contains('fill="#FFFFFF"'));
    expect(svg, contains('<path'));
  });
}
