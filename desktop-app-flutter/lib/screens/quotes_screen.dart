import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/quote.dart';
import '../state/quote_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/quote_card.dart';
import 'price_catalog_screen.dart';

/// Galería de cotizaciones — mismo patrón que BlogScreen/DashboardScreen.
class QuotesScreen extends StatelessWidget {
  final ValueChanged<Quote?> onOpenQuote;

  const QuotesScreen({super.key, required this.onOpenQuote});

  Future<void> _handleDelete(BuildContext context, Quote quote) async {
    final store = context.read<QuoteStore>();
    final title = quote.clientBusiness?.isNotEmpty == true ? quote.clientBusiness! : (quote.clientName ?? 'esta cotización');
    final confirmed = await confirmDeleteDialog(context, title);
    if (confirmed && quote.id != null) {
      await store.deleteQuote(quote.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<QuoteStore>();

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
                  Text('COTIZACIONES', style: AppTypography.display(fontSize: 32)),
                ],
              ),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PriceCatalogScreen())),
                    icon: const Icon(Icons.settings_outlined, size: 15),
                    label: Text('CATÁLOGO DE PRECIOS', style: AppTypography.mono(fontSize: 11)),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  ElevatedButton.icon(
                    onPressed: () => onOpenQuote(null),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('NUEVA COTIZACIÓN'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxxl),
          if (store.loading) Text('// cargando...', style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
          if (store.error != null) Text('// ${store.error}', style: AppTypography.mono(fontSize: 12, color: AppColors.neonRed)),
          if (!store.loading && store.error == null && store.quotes.isEmpty)
            Text('// no_hay_cotizaciones()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 320,
                mainAxisExtent: 260,
                crossAxisSpacing: AppSpacing.xxl,
                mainAxisSpacing: AppSpacing.xxl,
              ),
              itemCount: store.quotes.length,
              itemBuilder: (context, i) {
                final quote = store.quotes[i];
                return QuoteCard(
                  quote: quote,
                  onOpen: () => onOpenQuote(quote),
                  onDelete: () => _handleDelete(context, quote),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
