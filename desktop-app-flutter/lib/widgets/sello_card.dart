import 'package:flutter/material.dart';
import '../models/sellify_negocio.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class SelloCard extends StatefulWidget {
  final SellifyNegocio negocio;
  final VoidCallback onOpen;

  const SelloCard({super.key, required this.negocio, required this.onOpen});

  @override
  State<SelloCard> createState() => _SelloCardState();
}

class _SelloCardState extends State<SelloCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.negocio;
    final (borderColor, fg) = AppColors.sellifyEstadoColors(n.estado.label);
    final vencimiento = n.pagadoHasta != null ? '${n.pagadoHasta!.day.toString().padLeft(2, '0')}/${n.pagadoHasta!.month.toString().padLeft(2, '0')}/${n.pagadoHasta!.year}' : 'sin pagos';

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: InkWell(
        onTap: widget.onOpen,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          transform: Matrix4.translationValues(_hovering ? -2 : 0, _hovering ? -2 : 0, 0),
          decoration: BoxDecoration(
            color: AppColors.surfaceBlock,
            border: Border.all(color: _hovering ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
            boxShadow: _hovering ? AppColors.hardShadow(offset: 5) : AppColors.hardShadow(color: AppColors.borderDim, offset: 3),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(n.nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.sans(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.sm),
              Text(n.client.name, style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(border: Border.all(color: borderColor, width: 1)),
                child: Text(n.estado.label, style: AppTypography.mono(fontSize: 10, color: fg)),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Vence: $vencimiento', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
              const SizedBox(height: AppSpacing.xs),
              Text('${n.metricas.clientes} clientes · ${n.metricas.sellos30d} sellos/30d', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
              const Spacer(),
              const Divider(color: AppColors.borderDim, height: AppSpacing.xl),
              Text('\$${n.precioMensual.toStringAsFixed(0)}/mes', style: AppTypography.display(fontSize: 18)),
            ],
          ),
        ),
      ),
    );
  }
}
