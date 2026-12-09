import 'package:flutter/material.dart';
import '../../models/sellify_negocio.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

const int kMaxRecompensas = 5;

/// Editor de 1 a 5 recompensas escalonadas (ver FASE_C.md sección 1):
/// filas {sellos, premio}, la última siempre es la meta. Incluye atajos de
/// plantilla y la vista previa de la tarjeta que convence en la venta.
class RecompensasEditor extends StatefulWidget {
  final List<Recompensa> initial;
  final ValueChanged<List<Recompensa>> onChanged;

  /// Cuando el plan del negocio no incluye premios intermedios (ver
  /// `negocio.funciones.premiosIntermedios`), se oculta el botón de
  /// agregar y se muestra un aviso en su lugar. Las filas ya guardadas
  /// siguen siendo editables/eliminables.
  final bool bloqueadoAgregar;

  const RecompensasEditor({super.key, required this.initial, required this.onChanged, this.bloqueadoAgregar = false});

  @override
  State<RecompensasEditor> createState() => _RecompensasEditorState();
}

class _Fila {
  final TextEditingController sellos;
  final TextEditingController premio;
  _Fila(int sellos, String premio)
      : sellos = TextEditingController(text: sellos.toString()),
        premio = TextEditingController(text: premio);

  void dispose() {
    sellos.dispose();
    premio.dispose();
  }
}

class _RecompensasEditorState extends State<RecompensasEditor> {
  late List<_Fila> _filas;

  @override
  void initState() {
    super.initState();
    final base = widget.initial.isNotEmpty ? widget.initial : const [Recompensa(sellos: 10, premio: '')];
    _filas = [for (final r in base) _Fila(r.sellos, r.premio)];
  }

  @override
  void dispose() {
    for (final f in _filas) {
      f.dispose();
    }
    super.dispose();
  }

  void _emit() {
    final recompensas = [
      for (final f in _filas)
        Recompensa(sellos: int.tryParse(f.sellos.text) ?? 0, premio: f.premio.text.trim()),
    ]..sort((a, b) => a.sellos.compareTo(b.sellos));
    widget.onChanged(recompensas);
    setState(() {});
  }

  void _aplicarPlantilla(List<(int, String)> plantilla) {
    for (final f in _filas) {
      f.dispose();
    }
    setState(() {
      _filas = [for (final (sellos, premio) in plantilla) _Fila(sellos, premio)];
    });
    _emit();
  }

  String? _errorFila(int i) {
    final sellos = int.tryParse(_filas[i].sellos.text);
    if (sellos == null || sellos < 1 || sellos > 50) return 'Entre 1 y 50 sellos';
    for (var j = 0; j < _filas.length; j++) {
      if (j != i && int.tryParse(_filas[j].sellos.text) == sellos) return 'Ya hay otra recompensa con ese número';
    }
    final premio = _filas[i].premio.text.trim();
    if (premio.isEmpty) return 'El premio no puede estar vacío';
    if (premio.length > 80) return 'Máximo 80 caracteres';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final errores = [for (var i = 0; i < _filas.length; i++) _errorFila(i)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            _plantillaChip('Solo meta (10)', () => _aplicarPlantilla([(10, '')])),
            _plantillaChip('Cada 5 (5 y 10)', () => _aplicarPlantilla([(5, ''), (10, '')])),
            _plantillaChip('Bienvenida (2 y 10)', () => _aplicarPlantilla([(2, ''), (10, '')])),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        for (int i = 0; i < _filas.length; i++) _filaWidget(i, errores[i]),
        if (widget.bloqueadoAgregar)
          Row(
            children: [
              const Icon(Icons.lock_outline, size: 15, color: AppColors.textMuted),
              const SizedBox(width: AppSpacing.sm),
              Text('AGREGAR PREMIO INTERMEDIO — Disponible en Pro', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)),
            ],
          )
        else if (_filas.length < kMaxRecompensas)
          TextButton.icon(
            onPressed: () {
              setState(() => _filas.add(_Fila(10, '')));
              _emit();
            },
            icon: const Icon(Icons.add, size: 15, color: AppColors.neonRed),
            label: Text('AGREGAR PREMIO INTERMEDIO', style: AppTypography.mono(fontSize: 12, color: AppColors.neonRed)),
          ),
        const SizedBox(height: AppSpacing.xl),
        _preview(),
      ],
    );
  }

  Widget _plantillaChip(String label, VoidCallback onTap) => OutlinedButton(
        onPressed: onTap,
        child: Text(label, style: AppTypography.mono(fontSize: 11)),
      );

  Widget _filaWidget(int i, String? error) {
    final esMeta = i == _filas.length - 1;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border.all(color: error != null ? AppColors.neonRed : AppColors.borderDim, width: 1.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(esMeta ? 'META' : 'PREMIO INTERMEDIO', style: AppTypography.mono(fontSize: 10, fontWeight: FontWeight.bold, color: esMeta ? AppColors.neonRed : AppColors.textSecondary, letterSpacing: 1)),
              if (_filas.length > 1)
                InkWell(
                  onTap: () {
                    setState(() {
                      _filas[i].dispose();
                      _filas.removeAt(i);
                    });
                    _emit();
                  },
                  child: const Icon(Icons.delete_outline, size: 16, color: AppColors.textMuted),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 90,
                child: TextFormField(
                  controller: _filas[i].sellos,
                  keyboardType: TextInputType.number,
                  style: AppTypography.sans(fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Sellos'),
                  onChanged: (_) => _emit(),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextFormField(
                  controller: _filas[i].premio,
                  style: AppTypography.sans(fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Premio'),
                  onChanged: (_) => _emit(),
                ),
              ),
            ],
          ),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(error, style: AppTypography.mono(fontSize: 10, color: AppColors.neonRed))),
        ],
      ),
    );
  }

  Widget _preview() {
    final meta = int.tryParse(_filas.last.sellos.text) ?? 0;
    if (meta <= 0) return const SizedBox.shrink();
    final porSello = <int, String>{};
    for (final f in _filas) {
      final n = int.tryParse(f.sellos.text);
      if (n != null) porSello[n] = f.premio.text.trim();
    }
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(color: AppColors.surfaceBlock.withValues(alpha: 0.4), border: Border.all(color: AppColors.borderDim, width: 1.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('VISTA PREVIA DE LA TARJETA', style: AppTypography.sectionTitle()),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (int s = 1; s <= meta; s++) _selloDot(s, porSello[s]),
            ],
          ),
        ],
      ),
    );
  }

  Widget _selloDot(int numero, String? premio) {
    final tienePremio = premio != null;
    return Tooltip(
      message: tienePremio ? '$numero sellos → $premio' : '$numero sellos',
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: tienePremio ? AppColors.neonRed.withValues(alpha: 0.15) : Colors.transparent,
          border: Border.all(color: tienePremio ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
        ),
        child: Text('$numero', style: AppTypography.mono(fontSize: 10, color: tienePremio ? AppColors.neonRed : AppColors.textMuted)),
      ),
    );
  }
}
