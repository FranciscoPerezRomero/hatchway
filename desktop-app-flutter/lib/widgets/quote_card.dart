import 'package:flutter/material.dart';
import '../models/quote.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

const _statusColors = {
  'pendiente': AppColors.neonAmber,
  'aceptada': AppColors.neonGreen,
  'rechazada': AppColors.neonRed,
};

class QuoteCard extends StatefulWidget {
  final Quote quote;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  const QuoteCard({super.key, required this.quote, required this.onOpen, required this.onDelete});

  @override
  State<QuoteCard> createState() => _QuoteCardState();
}

class _QuoteCardState extends State<QuoteCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.quote;
    final statusColor = _statusColors[q.status] ?? AppColors.textMuted;
    final title = q.clientBusiness?.isNotEmpty == true ? q.clientBusiness! : (q.clientName ?? 'Sin nombre');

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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.sans(fontSize: 15, fontWeight: FontWeight.w700))),
                  InkWell(onTap: widget.onDelete, child: const Icon(Icons.delete_outline, size: 16, color: AppColors.textMuted)),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(border: Border.all(color: statusColor, width: 1)),
                child: Text(q.status.toUpperCase(), style: AppTypography.mono(fontSize: 10, color: statusColor)),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (q.clientContact != null && q.clientContact!.isNotEmpty)
                Text(q.clientContact!, style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary)),
              if (q.categories.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(spacing: 6, runSpacing: 4, children: q.categories.map((c) => _tag(c)).toList()),
              ],
              const Spacer(),
              const Divider(color: AppColors.borderDim, height: AppSpacing.lg),
              Text(
                q.total != null ? '\$${q.total!.toStringAsFixed(0)}' : '// sin_total',
                style: AppTypography.display(fontSize: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        color: AppColors.surfaceBlockAlt,
        child: Text(text, style: AppTypography.mono(fontSize: 9, color: AppColors.textMuted)),
      );
}
