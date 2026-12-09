import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../models/sellify_negocio.dart';
import '../services/sellify_cartel_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum _Formato { cartelA5, calcomania, imagen, qrSolo }

/// Pantalla de generación del cartel/QR — ver FASE_C.md sección 5. El PDF
/// y el PNG se pueden imprimir/guardar; el SVG del QR solo se guarda (no
/// hay visor de SVG nativo en el paquete `printing`).
class SelloCartelScreen extends StatefulWidget {
  final SellifyNegocio negocio;
  const SelloCartelScreen({super.key, required this.negocio});

  @override
  State<SelloCartelScreen> createState() => _SelloCartelScreenState();
}

class _SelloCartelScreenState extends State<SelloCartelScreen> {
  _Formato _formato = _Formato.cartelA5;

  bool get _esHttpsListo => widget.negocio.certificado == SellifyCertificado.listo;
  bool get _esInactivo => !widget.negocio.activo;

  Future<Uint8List> _bytesPdfOImagen() {
    switch (_formato) {
      case _Formato.cartelA5:
        return SellifyCartelService.generarCartel(widget.negocio, FormatoCartel.cartelA5);
      case _Formato.calcomania:
        return SellifyCartelService.generarCartel(widget.negocio, FormatoCartel.calcomania);
      case _Formato.imagen:
        return SellifyCartelService.generarCartel(widget.negocio, FormatoCartel.imagen);
      case _Formato.qrSolo:
        return SellifyCartelService.generarQrPng(widget.negocio);
    }
  }

  bool get _esPdf => _formato == _Formato.cartelA5 || _formato == _Formato.calcomania;

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _guardar() async {
    final slug = widget.negocio.slug;
    if (_formato == _Formato.qrSolo) {
      final svg = SellifyCartelService.generarQrSvg(widget.negocio);
      await _guardarBytes(Uint8List.fromList(svg.codeUnits), 'qr-$slug.svg');
      final png = await SellifyCartelService.generarQrPng(widget.negocio);
      await _guardarBytes(png, 'qr-$slug.png');
      return;
    }
    final nombre = switch (_formato) {
      _Formato.cartelA5 => 'cartel-$slug.pdf',
      _Formato.calcomania => 'calcomanias-$slug.pdf',
      _Formato.imagen => 'imagen-$slug.png',
      _Formato.qrSolo => 'qr-$slug.png',
    };
    await _guardarBytes(await _bytesPdfOImagen(), nombre);
  }

  Future<void> _guardarBytes(Uint8List bytes, String nombreSugerido) async {
    final path = await FilePicker.saveFile(dialogTitle: 'Guardar $nombreSugerido', fileName: nombreSugerido, bytes: bytes);
    if (path == null) return;
    try {
      final file = File(path);
      if (!await file.exists() || await file.length() != bytes.length) {
        await file.writeAsBytes(bytes);
      }
      _toast('Guardado: $path');
    } catch (_) {
      _toast('No se pudo guardar el archivo en $path');
    }
  }

  Future<void> _imprimir() async {
    await Printing.layoutPdf(onLayout: (_) => _bytesPdfOImagen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Cartel — ${widget.negocio.nombre}')),
      body: Column(
        children: [
          if (!_esHttpsListo) _aviso('El HTTPS aún no está activo: el QR abrirá un error. Puedes previsualizar, pero evita imprimir todavía.', AppColors.neonAmber),
          if (_esInactivo) _aviso('Este negocio está inactivo — confirma con el cliente antes de entregar el cartel.', AppColors.neonRed),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Wrap(
              spacing: AppSpacing.sm,
              children: [
                _formatoChip('CARTEL A5', _Formato.cartelA5),
                _formatoChip('CALCOMANÍA', _Formato.calcomania),
                _formatoChip('IMAGEN', _Formato.imagen),
                _formatoChip('QR SOLO (SVG+PNG)', _Formato.qrSolo),
              ],
            ),
          ),
          Expanded(child: _buildPreview()),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_esPdf)
                  OutlinedButton.icon(
                    onPressed: _esHttpsListo ? _imprimir : null,
                    icon: const Icon(Icons.print, size: 16),
                    label: const Text('IMPRIMIR'),
                  ),
                const SizedBox(width: AppSpacing.md),
                ElevatedButton.icon(onPressed: _guardar, icon: const Icon(Icons.download, size: 16), label: const Text('GUARDAR')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aviso(String texto, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      color: color.withValues(alpha: 0.08),
      child: Row(children: [
        Icon(Icons.warning_amber, size: 16, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(texto, style: AppTypography.mono(fontSize: 12, color: color))),
      ]),
    );
  }

  Widget _formatoChip(String label, _Formato formato) {
    final selected = _formato == formato;
    return InkWell(
      onTap: () => setState(() => _formato = formato),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0x1FFF2340) : Colors.transparent,
          border: Border.all(color: selected ? AppColors.neonRed : AppColors.borderDim, width: 1),
        ),
        child: Text(label, style: AppTypography.mono(fontSize: 11, color: selected ? AppColors.neonRed : AppColors.textSecondary)),
      ),
    );
  }

  Widget _buildPreview() {
    if (_formato == _Formato.qrSolo) {
      return FutureBuilder<Uint8List>(
        future: SellifyCartelService.generarQrPng(widget.negocio),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.memory(snapshot.data!, width: 280, height: 280),
                const SizedBox(height: AppSpacing.md),
                Text('Al diseñar: no cambies los colores del QR, no le pongas nada encima, imprímelo de al menos 3 cm.', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
              ],
            ),
          );
        },
      );
    }
    if (_formato == _Formato.imagen) {
      return FutureBuilder<Uint8List>(
        future: _bytesPdfOImagen(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          return Center(child: Image.memory(snapshot.data!, width: 320));
        },
      );
    }
    return PdfPreview(
      build: (format) => _bytesPdfOImagen(),
      canChangePageFormat: false,
      canChangeOrientation: false,
      allowPrinting: false,
      allowSharing: false,
    );
  }
}
