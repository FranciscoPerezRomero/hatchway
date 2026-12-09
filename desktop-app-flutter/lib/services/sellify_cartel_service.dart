import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:dio/dio.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr/qr.dart';

import '../models/sellify_negocio.dart';

/// Formatos imprimibles/rasterizados del cartel. El QR independiente (SVG +
/// PNG, para diseños externos) se genera con [generarQrSvg]/[generarQrPng],
/// no con este enum, porque el SVG no es un `Uint8List`.
enum FormatoCartel { cartelA5, calcomania, imagen }

/// Genera los materiales de "Sellos" (Sellito) en Hatchway. Sellify nunca
/// genera carteles ni QR: solo da `negocio.url`, que aquí se codifica tal
/// cual — ver reglas del QR en FASE_C.md sección 5.
class SellifyCartelService {
  SellifyCartelService._();

  static const _blanco = PdfColors.white;
  static const _fallbackPrimario = PdfColor.fromInt(0xFF1A1A1A);
  static const _fallbackSecundario = PdfColors.white;
  static const _fallbackTexto = PdfColor.fromInt(0xFF1A1A1A);
  static const _mutedGray = PdfColor.fromInt(0xFF8A8A8A);

  static Future<Uint8List> generarCartel(SellifyNegocio n, FormatoCartel formato) async {
    switch (formato) {
      case FormatoCartel.cartelA5:
        return _rasterizeOrSave(await _buildCartelA5Doc(n), rasterize: false);
      case FormatoCartel.calcomania:
        return _rasterizeOrSave(await _buildCalcomaniaDoc(n), rasterize: false);
      case FormatoCartel.imagen:
        // PNG 1080x1350 (4:5): página de 360x450pt, rasterizada a 216dpi
        // (1080 = 360 * 216 / 72), igual que el QR solo en PNG.
        return _rasterizeOrSave(
          await _buildImagenDoc(n),
          rasterize: true,
          dpi: 216,
        );
    }
  }

  /// QR independiente en SVG (vectorial), con la zona en blanco de 4 módulos
  /// ya incluida, fondo blanco y módulos negros. `size` son unidades de
  /// usuario del SVG (equivalen a píxeles a 1x).
  static String generarQrSvg(SellifyNegocio n, {double size = 2000}) {
    final moduleSize = size / (_moduleCount(n.url) + 8);
    final quiet = moduleSize * 4;
    final innerSize = size - quiet * 2;
    final inner = Barcode.qrCode(errorCorrectLevel: BarcodeQRCorrectionLevel.medium).toSvg(
      n.url,
      x: quiet,
      y: quiet,
      width: innerSize,
      height: innerSize,
      drawText: false,
      fullSvg: false,
    );
    return '<svg width="${_fmt(size)}" height="${_fmt(size)}" viewBox="0 0 ${_fmt(size)} ${_fmt(size)}" '
        'xmlns="http://www.w3.org/2000/svg">'
        '<rect width="${_fmt(size)}" height="${_fmt(size)}" fill="#FFFFFF"/>'
        '$inner'
        '</svg>';
  }

  /// QR independiente en PNG 2000x2000 px, mismas reglas que [generarQrSvg].
  static Future<Uint8List> generarQrPng(SellifyNegocio n) async {
    const pagePt = 500.0;
    const dpi = 288.0; // 2000 = 500 * 288 / 72
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(pagePt, pagePt, marginAll: 0),
        build: (context) => _qrBox(n.url, boxSize: pagePt),
      ),
    );
    return _rasterizeOrSave(doc, rasterize: true, dpi: dpi);
  }

  // ---------------------------------------------------------------------
  // Construcción de documentos
  // ---------------------------------------------------------------------

  static Future<pw.Document> _buildCartelA5Doc(SellifyNegocio n) async {
    final fonts = await _Fonts.load();
    final tema = n.tema;
    final colorPrimario = _hexToPdfColor(tema.colorPrimario, _fallbackPrimario);
    final colorSecundario = _hexToPdfColor(tema.colorSecundario, _fallbackSecundario);
    final colorTexto = _hexToPdfColor(tema.colorTexto, _fallbackTexto);
    final logo = await _cargarLogo(n.logo);

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold));
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        build: (context) => pw.Container(
          color: colorSecundario,
          padding: const pw.EdgeInsets.all(24),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.SizedBox(height: 8),
              if (logo != null) _logoImage(logo, maxHeight: 56),
              _nombreHeader(n, colorPrimario, fonts),
              pw.SizedBox(height: 14),
              _rewardsBlock(n.recompensas, colorTexto, fonts, big: true),
              pw.Spacer(),
              _qrBox(n.url, boxSize: 9.5 * PdfPageFormat.cm),
              pw.SizedBox(height: 10),
              pw.Text('Escanea con la cámara de tu celular', style: pw.TextStyle(font: fonts.bold, fontSize: 11, color: colorTexto)),
              pw.SizedBox(height: 4),
              pw.Text(n.url, style: pw.TextStyle(font: fonts.mono, fontSize: 7, color: _mutedGray)),
              pw.Spacer(),
              pw.Text('Tarjeta digital por Sellito', style: pw.TextStyle(font: fonts.mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5)),
            ],
          ),
        ),
      ),
    );
    return doc;
  }

  static Future<pw.Document> _buildCalcomaniaDoc(SellifyNegocio n) async {
    final fonts = await _Fonts.load();
    final tema = n.tema;
    final colorPrimario = _hexToPdfColor(tema.colorPrimario, _fallbackPrimario);
    final colorTexto = _hexToPdfColor(tema.colorTexto, _fallbackTexto);

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold));
    final sticker = pw.Container(
      width: 6 * PdfPageFormat.cm,
      height: 6 * PdfPageFormat.cm,
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: const PdfColor.fromInt(0xFFD9D9D9), width: 0.5)),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            '${tema.iconoSello ?? ''} ${n.nombre}'.trim(),
            maxLines: 1,
            overflow: pw.TextOverflow.clip,
            style: pw.TextStyle(font: fonts.bold, fontSize: 9, color: colorPrimario),
          ),
          pw.SizedBox(height: 6),
          _qrBox(n.url, boxSize: 4.2 * PdfPageFormat.cm),
          pw.SizedBox(height: 6),
          pw.Text('Escanea para tu tarjeta', style: pw.TextStyle(font: fonts.regular, fontSize: 6.5, color: colorTexto)),
        ],
      ),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.letter,
        build: (context) => pw.Center(
          child: pw.Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(6, (_) => sticker),
          ),
        ),
      ),
    );
    return doc;
  }

  static Future<pw.Document> _buildImagenDoc(SellifyNegocio n) async {
    final fonts = await _Fonts.load();
    final tema = n.tema;
    final colorPrimario = _hexToPdfColor(tema.colorPrimario, _fallbackPrimario);
    final colorSecundario = _hexToPdfColor(tema.colorSecundario, _fallbackSecundario);
    final colorTexto = _hexToPdfColor(tema.colorTexto, _fallbackTexto);
    final logo = await _cargarLogo(n.logo);

    const pageW = 360.0;
    const pageH = 450.0;

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold));
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(pageW, pageH, marginAll: 0),
        build: (context) => pw.Container(
          width: pageW,
          height: pageH,
          color: colorSecundario,
          padding: const pw.EdgeInsets.all(20),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.SizedBox(height: 6),
              if (logo != null) _logoImage(logo, maxHeight: 44),
              _nombreHeader(n, colorPrimario, fonts),
              pw.SizedBox(height: 10),
              _rewardsBlock(n.recompensas, colorTexto, fonts, big: false),
              pw.Spacer(),
              _qrBox(n.url, boxSize: 190),
              pw.SizedBox(height: 8),
              pw.Text('Escanea con la cámara de tu celular', style: pw.TextStyle(font: fonts.bold, fontSize: 9, color: colorTexto)),
              pw.Spacer(),
              pw.Text('Tarjeta digital por Sellito', style: pw.TextStyle(font: fonts.mono, fontSize: 6, color: _mutedGray)),
            ],
          ),
        ),
      ),
    );
    return doc;
  }

  // ---------------------------------------------------------------------
  // Helpers de contenido
  // ---------------------------------------------------------------------

  /// Descarga `negocio.logo` (WebP) y lo decodifica a PNG — el paquete
  /// `pdf` no dibuja WebP directamente. Si falla la descarga o el archivo
  /// no es una imagen válida, el cartel se genera sin logo; nunca debe
  /// fallar por esto (ver personalización.md sección 1.5).
  static Future<pw.ImageProvider?> _cargarLogo(String? url) async {
    if (url == null) return null;
    try {
      final respuesta = await Dio().get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
      final bytes = respuesta.data;
      if (bytes == null) return null;
      final decoded = img.decodeImage(Uint8List.fromList(bytes));
      if (decoded == null) return null;
      return pw.MemoryImage(img.encodePng(decoded));
    } catch (_) {
      return null;
    }
  }

  /// El logo va siempre arriba del nombre, nunca sobre el QR ni dentro de
  /// su zona en blanco.
  static pw.Widget _logoImage(pw.ImageProvider logo, {required double maxHeight}) => pw.Container(
        constraints: pw.BoxConstraints(maxHeight: maxHeight),
        margin: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Image(logo, fit: pw.BoxFit.contain),
      );

  static pw.Widget _nombreHeader(SellifyNegocio n, PdfColor colorPrimario, _Fonts fonts) {
    final icono = n.tema.iconoSello;
    return pw.Text(
      icono != null && icono.isNotEmpty ? '$icono  ${n.nombre}' : n.nombre,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(font: fonts.bold, fontSize: 18, color: colorPrimario),
    );
  }

  /// "Junta N sellos y llévate X" si hay una sola recompensa; con varias,
  /// un título y una línea por premio con la meta resaltada.
  static pw.Widget _rewardsBlock(List<Recompensa> recompensas, PdfColor colorTexto, _Fonts fonts, {required bool big}) {
    if (recompensas.length <= 1) {
      final r = recompensas.last;
      return pw.RichText(
        textAlign: pw.TextAlign.center,
        text: pw.TextSpan(style: pw.TextStyle(font: fonts.regular, fontSize: big ? 13 : 10, color: colorTexto), children: [
          const pw.TextSpan(text: 'Junta '),
          pw.TextSpan(text: '${r.sellos}', style: pw.TextStyle(font: fonts.bold)),
          const pw.TextSpan(text: ' sellos y llévate '),
          pw.TextSpan(text: r.premio, style: pw.TextStyle(font: fonts.bold)),
        ]),
      );
    }

    final fontSize = recompensas.length >= 4 ? (big ? 10.0 : 8.0) : (big ? 12.0 : 9.0);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text('Junta sellos y gana', style: pw.TextStyle(font: fonts.bold, fontSize: fontSize + 2, color: colorTexto)),
        pw.SizedBox(height: 4),
        for (final r in recompensas)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
            child: pw.RichText(
              textAlign: pw.TextAlign.center,
              text: pw.TextSpan(
                style: pw.TextStyle(font: fonts.regular, fontSize: fontSize, color: colorTexto),
                children: [
                  pw.TextSpan(text: '${r.sellos}', style: pw.TextStyle(font: fonts.bold, fontSize: r == recompensas.last ? fontSize + 1.5 : fontSize)),
                  const pw.TextSpan(text: ' sellos → '),
                  pw.TextSpan(text: r.premio, style: pw.TextStyle(font: r == recompensas.last ? fonts.bold : fonts.regular)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Caja blanca con el QR negro y la zona en blanco de exactamente 4
  /// módulos alrededor (ver FASE_C.md sección 5: "reglas del QR"). `boxSize`
  /// es el tamaño total (QR + zona en blanco), en puntos PDF.
  static pw.Widget _qrBox(String url, {required double boxSize}) {
    final moduleCount = _moduleCount(url);
    final moduleSize = boxSize / (moduleCount + 8);
    final quiet = moduleSize * 4;
    final innerSize = boxSize - quiet * 2;
    return pw.Container(
      width: boxSize,
      height: boxSize,
      color: _blanco,
      padding: pw.EdgeInsets.all(quiet),
      child: pw.BarcodeWidget(
        barcode: Barcode.qrCode(errorCorrectLevel: BarcodeQRCorrectionLevel.medium),
        data: url,
        width: innerSize,
        height: innerSize,
        drawText: false,
        color: PdfColors.black,
      ),
    );
  }

  static int _moduleCount(String url) => QrCode.fromData(data: url, errorCorrectLevel: QrErrorCorrectLevel.M).moduleCount;

  static String _fmt(double d) => d.toStringAsFixed(3);

  static PdfColor _hexToPdfColor(String? hex, PdfColor fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return fallback;
    return PdfColor.fromInt(0xFF000000 | value);
  }

  static Future<Uint8List> _rasterizeOrSave(pw.Document doc, {required bool rasterize, double dpi = 150}) async {
    final bytes = await doc.save();
    if (!rasterize) return bytes;
    final pages = Printing.raster(bytes, dpi: dpi);
    final page = await pages.first;
    return page.toPng();
  }
}

class _Fonts {
  final pw.Font regular;
  final pw.Font bold;
  final pw.Font mono;

  _Fonts({required this.regular, required this.bold, required this.mono});

  static Future<_Fonts> load() async => _Fonts(
        regular: await PdfGoogleFonts.interRegular(),
        bold: await PdfGoogleFonts.interBold(),
        mono: await PdfGoogleFonts.jetBrainsMonoRegular(),
      );
}
