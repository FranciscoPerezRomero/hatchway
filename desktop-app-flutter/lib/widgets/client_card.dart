import 'package:flutter/material.dart';
import '../models/client.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class ClientCard extends StatefulWidget {
  final Client client;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  const ClientCard({super.key, required this.client, required this.onOpen, required this.onDelete});

  @override
  State<ClientCard> createState() => _ClientCardState();
}

class _ClientCardState extends State<ClientCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.client;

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
                  Expanded(child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.sans(fontSize: 15, fontWeight: FontWeight.w700))),
                  InkWell(onTap: widget.onDelete, child: const Icon(Icons.delete_outline, size: 16, color: AppColors.textMuted)),
                ],
              ),
              if (c.company != null && c.company!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(c.company!, style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary)),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (c.email != null && c.email!.isNotEmpty) Text(c.email!, style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary)),
              if (c.phone != null && c.phone!.isNotEmpty) Text(c.phone!, style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}
