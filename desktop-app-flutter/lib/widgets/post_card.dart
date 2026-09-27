import 'package:flutter/material.dart';
import '../models/post.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class PostCard extends StatefulWidget {
  final Post post;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const PostCard({super.key, required this.post, required this.onEdit, required this.onDelete});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final (pubBorder, pubFg) = AppColors.publishedPillColors(p.isPublished);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(_hovering ? -2 : 0, _hovering ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: AppColors.surfaceBlock,
          border: Border.all(color: _hovering ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
          boxShadow: _hovering ? AppColors.hardShadow(offset: 5) : AppColors.hardShadow(color: AppColors.borderDim, offset: 3),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: (p.coverImageUrl != null && p.coverImageUrl!.isNotEmpty)
                      ? Image.network(p.coverImageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _placeholder())
                      : _placeholder(),
                ),
                if (_hovering)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Row(
                      children: [
                        _iconBtn(Icons.edit_outlined, widget.onEdit),
                        const SizedBox(width: 6),
                        _iconBtn(Icons.delete_outline, widget.onDelete),
                      ],
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.sans(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.xs),
                  _pill(p.isPublished ? 'PUBLICADO' : 'BORRADOR', pubBorder, pubFg),
                  if (p.excerpt != null && p.excerpt!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(p.excerpt!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                  if (p.tags.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(spacing: 6, runSpacing: 4, children: p.tags.take(3).map((t) => _pill(t, AppColors.borderDim, AppColors.textMuted)).toList()),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
        color: AppColors.surfaceBlockAlt,
        alignment: Alignment.center,
        child: Text('// sin_portada()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)),
      );

  Widget _iconBtn(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.85), border: Border.all(color: AppColors.borderWhite, width: 1)),
          child: Icon(icon, size: 14, color: Colors.white),
        ),
      );

  Widget _pill(String text, Color borderColor, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(border: Border.all(color: borderColor, width: 1)),
        child: Text(text, style: AppTypography.mono(fontSize: 10, color: fg)),
      );
}
