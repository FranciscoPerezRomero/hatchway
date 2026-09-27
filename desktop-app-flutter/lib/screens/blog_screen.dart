import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/post.dart';
import '../state/post_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/post_card.dart';

/// Galería de posts del blog — mismo patrón que DashboardScreen.
class BlogScreen extends StatelessWidget {
  final ValueChanged<Post?> onOpenPost;

  const BlogScreen({super.key, required this.onOpenPost});

  Future<void> _handleDelete(BuildContext context, Post post) async {
    final store = context.read<PostStore>();
    final confirmed = await confirmDeleteDialog(context, post.title);
    if (confirmed && post.id != null) {
      await store.deletePost(post.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PostStore>();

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
                  Text('BLOG', style: AppTypography.display(fontSize: 32)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => onOpenPost(null),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('NUEVO POST'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxxl),
          if (store.loading) Text('// cargando...', style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
          if (store.error != null) Text('// ${store.error}', style: AppTypography.mono(fontSize: 12, color: AppColors.neonRed)),
          if (!store.loading && store.error == null && store.posts.isEmpty)
            Text('// no_hay_posts()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 360,
                mainAxisExtent: 380,
                crossAxisSpacing: AppSpacing.xxl,
                mainAxisSpacing: AppSpacing.xxl,
              ),
              itemCount: store.posts.length,
              itemBuilder: (context, i) {
                final post = store.posts[i];
                return PostCard(
                  post: post,
                  onEdit: () => onOpenPost(post),
                  onDelete: () => _handleDelete(context, post),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
