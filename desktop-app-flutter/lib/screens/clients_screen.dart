import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/client.dart';
import '../state/client_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/client_card.dart';
import '../widgets/confirm_delete_dialog.dart';

/// Galería de clientes — mismo patrón que BlogScreen/QuotesScreen, con
/// buscador (filtra por nombre/empresa en el backend vía ?search=).
class ClientsScreen extends StatefulWidget {
  final ValueChanged<Client?> onOpenClient;

  const ClientsScreen({super.key, required this.onOpenClient});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleDelete(BuildContext context, Client client) async {
    final store = context.read<ClientStore>();
    final confirmed = await confirmDeleteDialog(context, client.name);
    if (confirmed && client.id != null) {
      await store.deleteClient(client.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ClientStore>();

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
                  Text('CLIENTES', style: AppTypography.display(fontSize: 32)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => widget.onOpenClient(null),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('NUEVO CLIENTE'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SizedBox(
            width: 360,
            child: TextField(
              controller: _searchController,
              style: AppTypography.sans(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre o empresa…',
                prefixIcon: Icon(Icons.search, size: 18, color: AppColors.textMuted),
                isDense: true,
              ),
              onSubmitted: (v) => context.read<ClientStore>().fetchClients(search: v),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (store.loading) Text('// cargando...', style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
          if (store.error != null) Text('// ${store.error}', style: AppTypography.mono(fontSize: 12, color: AppColors.neonRed)),
          if (!store.loading && store.error == null && store.clients.isEmpty)
            Text('// no_hay_clientes()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 320,
                mainAxisExtent: 170,
                crossAxisSpacing: AppSpacing.xxl,
                mainAxisSpacing: AppSpacing.xxl,
              ),
              itemCount: store.clients.length,
              itemBuilder: (context, i) {
                final client = store.clients[i];
                return ClientCard(
                  client: client,
                  onOpen: () => widget.onOpenClient(client),
                  onDelete: () => _handleDelete(context, client),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
