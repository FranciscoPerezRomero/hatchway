import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sellify_negocio.dart';
import '../state/sellify_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/sello_card.dart';

/// Galería de negocios de "Sellos" (Sellito) — mismo patrón que
/// ClientsScreen, con filtro por estado en vez de buscador de texto.
class SellosScreen extends StatefulWidget {
  final ValueChanged<SellifyNegocio?> onOpenNegocio;
  final VoidCallback onNuevoNegocio;

  const SellosScreen({super.key, required this.onOpenNegocio, required this.onNuevoNegocio});

  @override
  State<SellosScreen> createState() => _SellosScreenState();
}

class _SellosScreenState extends State<SellosScreen> {
  SellifyEstado? _filtro;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<SellifyStore>().fetchNegocios());
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SellifyStore>();
    final negocios = _filtro == null ? store.negocios : store.negocios.where((n) => n.estado == _filtro).toList();

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(width: 64, height: 4, color: AppColors.neonRed, margin: const EdgeInsets.only(bottom: AppSpacing.sm)),
                  Text('SELLOS', style: AppTypography.display(fontSize: 32)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: widget.onNuevoNegocio,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('NUEVO NEGOCIO'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              _filtroChip('TODOS', null),
              for (final e in SellifyEstado.values) _filtroChip(e.label, e),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          if (store.loading) Text('// cargando...', style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
          if (store.error != null) Text('// ${store.error}', style: AppTypography.mono(fontSize: 12, color: AppColors.neonRed)),
          if (!store.loading && store.error == null && negocios.isEmpty)
            Text('// no_hay_negocios()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 320,
                mainAxisExtent: 224,
                crossAxisSpacing: AppSpacing.xxl,
                mainAxisSpacing: AppSpacing.xxl,
              ),
              itemCount: negocios.length,
              itemBuilder: (context, i) => SelloCard(negocio: negocios[i], onOpen: () => widget.onOpenNegocio(negocios[i])),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtroChip(String label, SellifyEstado? estado) {
    final selected = _filtro == estado;
    return InkWell(
      onTap: () => setState(() => _filtro = estado),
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
}
