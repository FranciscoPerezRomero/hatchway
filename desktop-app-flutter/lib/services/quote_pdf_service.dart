import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../config/company_info.dart';
import '../models/quote.dart';

/// Genera el PDF de una cotización para enviar/imprimir. Pensado para
/// impresión barata: fondo blanco, texto en gris oscuro, el rojo de marca
/// solo como línea o texto pequeño — nunca como relleno sólido grande
/// (a diferencia de la UI de la app, que sí usa fondo negro real).
class QuotePdfService {
  QuotePdfService._();

  static const _ink = PdfColor.fromInt(0xFF1A1A1A);
  static const _textGray = PdfColor.fromInt(0xFF4A4A4A);
  static const _mutedGray = PdfColor.fromInt(0xFF8A8A8A);
  static const _lineGray = PdfColor.fromInt(0xFFD9D9D9);
  static const _rowShade = PdfColor.fromInt(0xFFF4F4F4);
  static const _accentRed = PdfColor.fromInt(0xFFFF1744);

  static Future<Uint8List> buildQuotePdf(Quote quote) async {
    final regular = await PdfGoogleFonts.interRegular();
    final bold = await PdfGoogleFonts.interBold();
    final mono = await PdfGoogleFonts.jetBrainsMonoRegular();

    Uint8List? logoBytes;
    try {
      final data = await rootBundle.load(CompanyInfo.logoAssetPath);
      logoBytes = data.buffer.asUint8List();
    } catch (_) {
      logoBytes = null;
    }

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));

    final ref = 'COT-${(quote.id ?? 0).toString().padLeft(4, '0')}';
    final date = quote.createdAt ?? DateTime.now();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter.copyWith(marginLeft: 40, marginRight: 40, marginTop: 40, marginBottom: 32),
        footer: (context) => _buildFooter(context, mono),
        build: (context) => [
          _buildHeader(logoBytes, mono, bold, regular),
          _buildMeta(quote, ref, date, mono, bold),
          // Cliente + totales van lado a lado en un bloque fijo — así los
          // totales nunca quedan a merced de un salto de página en medio
          // de una lista de ítems larga (como sí pasaba al ponerlos al final).
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(flex: 2, child: _buildClientBox(quote, mono, bold, regular)),
              pw.SizedBox(width: 14),
              pw.Expanded(child: _buildTotals(quote.lineItems, mono, bold)),
            ],
          ),
          pw.SizedBox(height: 20),
          _itemsHeaderRow(mono),
          ..._buildItemsSections(quote.lineItems, mono, bold, regular),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildHeader(Uint8List? logoBytes, pw.Font mono, pw.Font bold, pw.Font regular) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _logoBox(logoBytes, mono),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(CompanyInfo.name.toUpperCase(), style: pw.TextStyle(font: bold, fontSize: 20, color: _ink, letterSpacing: 1)),
                pw.SizedBox(height: 2),
                pw.Text(CompanyInfo.tagline, style: pw.TextStyle(font: regular, fontSize: 9, color: _textGray)),
                pw.SizedBox(height: 6),
                if (CompanyInfo.email.isNotEmpty) pw.Text(CompanyInfo.email, style: pw.TextStyle(font: mono, fontSize: 8, color: _mutedGray)),
                if (CompanyInfo.phone.isNotEmpty) pw.Text(CompanyInfo.phone, style: pw.TextStyle(font: mono, fontSize: 8, color: _mutedGray)),
                if (CompanyInfo.website.isNotEmpty) pw.Text(CompanyInfo.website, style: pw.TextStyle(font: mono, fontSize: 8, color: _mutedGray)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Container(height: 2, color: _accentRed),
      ],
    );
  }

  static pw.Widget _logoBox(Uint8List? logoBytes, pw.Font mono) {
    if (logoBytes != null) {
      return pw.Container(
        width: 130,
        height: 60,
        alignment: pw.Alignment.centerLeft,
        child: pw.Image(pw.MemoryImage(logoBytes), fit: pw.BoxFit.contain),
      );
    }
    return pw.Container(
      width: 130,
      height: 60,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _lineGray, width: 1)),
      child: pw.Text('ESPACIO PARA LOGO', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5)),
    );
  }

  static pw.Widget _buildMeta(Quote quote, String ref, DateTime date, pw.Font mono, pw.Font bold) {
    final dateStr = '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 16),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text('COTIZACIÓN $ref', style: pw.TextStyle(font: bold, fontSize: 16, color: _ink)),
          pw.Row(children: [
            _metaChip('FECHA', dateStr, mono),
            pw.SizedBox(width: 20),
            _metaChip('ESTADO', quote.status.toUpperCase(), mono),
            pw.SizedBox(width: 20),
            _metaChip('VÁLIDA POR', '${CompanyInfo.quoteValidityDays} DÍAS', mono),
          ]),
        ],
      ),
    );
  }

  static pw.Widget _metaChip(String label, String value, pw.Font mono) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5)),
          pw.SizedBox(height: 2),
          pw.Text(value, style: pw.TextStyle(font: mono, fontSize: 9, color: _ink)),
        ],
      );

  static pw.Widget _buildClientBox(Quote quote, pw.Font mono, pw.Font bold, pw.Font regular) {
    final rows = <pw.Widget>[];
    void addRow(String label, String? value) {
      if (value == null || value.trim().isEmpty) return;
      rows.add(pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 110, child: pw.Text(label, style: pw.TextStyle(font: mono, fontSize: 8, color: _mutedGray))),
          pw.Expanded(child: pw.Text(value, style: pw.TextStyle(font: regular, fontSize: 10, color: _ink))),
        ]),
      ));
    }

    addRow('NOMBRE', quote.clientName);
    addRow('NEGOCIO', quote.clientBusiness);
    addRow('CONTACTO', quote.clientContact);
    if (quote.categories.isNotEmpty) addRow('SERVICIOS', quote.categories.join(', '));
    addRow('PRESUPUESTO', quote.budgetRange);
    addRow('DESCRIPCIÓN', quote.problemDescription);

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _lineGray, width: 1)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('COTIZADO PARA', style: pw.TextStyle(font: bold, fontSize: 9, color: _accentRed, letterSpacing: 1)),
          pw.SizedBox(height: 10),
          if (rows.isEmpty) pw.Text('Sin datos del cliente.', style: pw.TextStyle(font: regular, fontSize: 9, color: _mutedGray)) else ...rows,
        ],
      ),
    );
  }

  static pw.Widget _itemsHeaderRow(pw.Font mono) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _lineGray, width: 1))),
        child: pw.Row(children: [
          pw.Expanded(flex: 3, child: pw.Text('ÍTEM', style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5))),
          pw.SizedBox(width: 40, child: pw.Text('CANT', style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5))),
          pw.SizedBox(width: 70, child: pw.Text('PRECIO', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5))),
          pw.SizedBox(width: 90, child: pw.Text('RECURRENTE', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5))),
          pw.SizedBox(width: 80, child: pw.Text('TOTAL', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray, letterSpacing: 0.5))),
        ]),
      );

  static List<pw.Widget> _buildItemsSections(List<QuoteLineItem> items, pw.Font mono, pw.Font bold, pw.Font regular) {
    final byCategory = <String, List<QuoteLineItem>>{};
    for (final li in items) {
      byCategory.putIfAbsent(li.category, () => []).add(li);
    }

    final widgets = <pw.Widget>[];
    if (items.isEmpty) {
      widgets.add(pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 12),
        child: pw.Text('Sin ítems.', style: pw.TextStyle(font: regular, fontSize: 9, color: _mutedGray)),
      ));
      return widgets;
    }

    var rowIndex = 0;
    for (final entry in byCategory.entries) {
      widgets.add(pw.Container(
        margin: const pw.EdgeInsets.only(top: 14, bottom: 6),
        padding: const pw.EdgeInsets.only(left: 8, top: 2, bottom: 2),
        decoration: const pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: _accentRed, width: 3))),
        child: pw.Text(entry.key.toUpperCase(), style: pw.TextStyle(font: bold, fontSize: 10, color: _ink, letterSpacing: 0.8)),
      ));
      for (final li in entry.value) {
        final shaded = rowIndex.isEven;
        rowIndex++;
        final hasRecurring = li.recurringPrice != null && li.recurringPrice! > 0;
        widgets.add(pw.Container(
          color: shaded ? _rowShade : PdfColors.white,
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: pw.Row(children: [
            pw.Expanded(flex: 3, child: pw.Text(li.name, style: pw.TextStyle(font: regular, fontSize: 9.5, color: _ink))),
            pw.SizedBox(width: 40, child: pw.Text('x${li.quantity}', style: pw.TextStyle(font: mono, fontSize: 9, color: _textGray))),
            pw.SizedBox(width: 70, child: pw.Text('\$${li.price.toStringAsFixed(0)}', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: mono, fontSize: 9, color: _textGray))),
            pw.SizedBox(
              width: 90,
              child: pw.Text(
                hasRecurring ? '+\$${li.recurringPrice!.toStringAsFixed(0)}${li.recurringLabel ?? ''}' : '-',
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(font: mono, fontSize: 8.5, color: _mutedGray),
              ),
            ),
            pw.SizedBox(
              width: 80,
              child: pw.Text('\$${(li.price * li.quantity).toStringAsFixed(0)}', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: bold, fontSize: 9.5, color: _ink)),
            ),
          ]),
        ));
        // Cada línea del desglose se agrega como su propio widget suelto en
        // la lista de nivel superior (no anidado dentro de una Columna
        // compartida) — así el paginador de MultiPage puede repartirlas de
        // a una entre lo que quede de la página actual y la siguiente. Si
        // fueran un solo bloque, al no caber completo se mandaría entero a
        // la página siguiente y dejaría un hueco en blanco (el bug original).
        widgets.addAll(_buildItemBreakdownLines(li, mono, bold));
      }
    }
    return widgets;
  }

  static List<pw.Widget> _buildItemBreakdownLines(QuoteLineItem li, pw.Font mono, pw.Font bold) {
    if (li.includes.isEmpty && li.excludes.isEmpty) return [];
    final lines = <pw.Widget>[];
    if (li.includes.isNotEmpty) {
      lines.add(pw.Padding(
        padding: const pw.EdgeInsets.only(left: 12, top: 4),
        child: pw.Text('INCLUYE', style: pw.TextStyle(font: bold, fontSize: 6.5, color: _mutedGray, letterSpacing: 0.5)),
      ));
      for (final line in li.includes) {
        lines.add(pw.Padding(
          padding: const pw.EdgeInsets.only(left: 16, top: 1.5),
          child: pw.Text('+ $line', style: pw.TextStyle(font: mono, fontSize: 7.5, color: _textGray)),
        ));
      }
    }
    if (li.excludes.isNotEmpty) {
      lines.add(pw.Padding(
        padding: const pw.EdgeInsets.only(left: 12, top: 4),
        child: pw.Text('NO INCLUYE', style: pw.TextStyle(font: bold, fontSize: 6.5, color: _mutedGray, letterSpacing: 0.5)),
      ));
      for (final line in li.excludes) {
        lines.add(pw.Padding(
          padding: const pw.EdgeInsets.only(left: 16, top: 1.5),
          child: pw.Text('- $line', style: pw.TextStyle(font: mono, fontSize: 7.5, color: _mutedGray)),
        ));
      }
    }
    lines.add(pw.SizedBox(height: 6));
    return lines;
  }

  static Map<String, double> _recurringByLabel(List<QuoteLineItem> items) {
    final map = <String, double>{};
    for (final li in items) {
      if (li.recurringPrice == null || li.recurringPrice == 0) continue;
      final label = li.recurringLabel ?? '/mes';
      map[label] = (map[label] ?? 0) + li.recurringPrice! * li.quantity;
    }
    return map;
  }

  static pw.Widget _buildTotals(List<QuoteLineItem> items, pw.Font mono, pw.Font bold) {
    final total = items.fold<double>(0, (sum, li) => sum + li.price * li.quantity);
    final byLabel = _recurringByLabel(items);
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _ink, width: 1.2)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('PAGO ÚNICO', style: pw.TextStyle(font: mono, fontSize: 8, color: _mutedGray, letterSpacing: 1)),
          pw.SizedBox(height: 2),
          pw.Text('\$${total.toStringAsFixed(0)}', style: pw.TextStyle(font: bold, fontSize: 20, color: _ink)),
          if (byLabel.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text('RECURRENTE', style: pw.TextStyle(font: mono, fontSize: 8, color: _mutedGray, letterSpacing: 1)),
            pw.SizedBox(height: 2),
            for (final e in byLabel.entries) pw.Text('\$${e.value.toStringAsFixed(0)}${e.key}', style: pw.TextStyle(font: bold, fontSize: 14, color: _accentRed)),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context context, pw.Font mono) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _lineGray, width: 0.8))),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              'Generado por ${CompanyInfo.name} - Cotización válida por ${CompanyInfo.quoteValidityDays} días desde su emisión.',
              style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray),
            ),
          ),
          pw.Text('Página ${context.pageNumber} / ${context.pagesCount}', style: pw.TextStyle(font: mono, fontSize: 7, color: _mutedGray)),
        ],
      ),
    );
  }
}
