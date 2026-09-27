import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/price_catalog_item.dart';
import '../state/price_catalog_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/confirm_delete_dialog.dart';

/// Administración del catálogo de precios — pantalla independiente (no
/// vive en el sidebar), abierta desde QuotesScreen. Editar/desactivar un
/// ítem aquí nunca afecta cotizaciones ya guardadas (son snapshots).
class PriceCatalogScreen extends StatefulWidget {
  const PriceCatalogScreen({super.key});

  @override
  State<PriceCatalogScreen> createState() => _PriceCatalogScreenState();
}

class _PriceCatalogScreenState extends State<PriceCatalogScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<PriceCatalogStore>().fetchItems());
  }

  Future<void> _openEditor(PriceCatalogItem? item) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PriceItemEditorDialog(initial: item),
    );
  }

  Future<void> _handleDelete(PriceCatalogItem item) async {
    final store = context.read<PriceCatalogStore>();
    final confirmed = await confirmDeleteDialog(context, item.name);
    if (confirmed && item.id != null) {
      await store.deleteItem(item.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PriceCatalogStore>();
    final byCategory = <String, List<PriceCatalogItem>>{};
    for (final item in store.items) {
      byCategory.putIfAbsent(item.category, () => []).add(item);
    }

    return Scaffold(
      backgroundColor: AppColors.bgBlack,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.xl),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: const BoxDecoration(border: Border.fromBorderSide(BorderSide(color: AppColors.borderDim, width: 1.5))),
                        child: Row(
                          children: [
                            const Icon(Icons.arrow_back, size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: AppSpacing.xs),
                            Text('VOLVER', style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xl),
                    Text('CATÁLOGO DE PRECIOS', style: AppTypography.display(fontSize: 24)),
                  ],
                ),
                Container(
                  decoration: BoxDecoration(boxShadow: AppColors.hardShadow(offset: 4)),
                  child: ElevatedButton.icon(
                    onPressed: () => _openEditor(null),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('NUEVO ÍTEM'),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xxxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: byCategory.entries.map((entry) => _categoryBlock(entry.key, entry.value)).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryBlock(String category, List<PriceCatalogItem> items) {
    items.sort((a, b) => a.order.compareTo(b.order));
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xxl),
      decoration: BoxDecoration(color: AppColors.surfaceBlock.withValues(alpha: 0.4), border: Border.all(color: AppColors.borderDim, width: 1.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5), left: BorderSide(color: AppColors.neonRed, width: 3))),
            child: Text('// ${category.toUpperCase()}', style: AppTypography.sectionTitle()),
          ),
          for (final item in items) _itemRow(item),
        ],
      ),
    );
  }

  Widget _itemRow(PriceCatalogItem item) {
    return InkWell(
      onTap: () => _openEditor(item),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1))),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(item.name, style: AppTypography.sans(fontSize: 13, fontWeight: FontWeight.w700, color: item.isActive ? AppColors.textPrimary : AppColors.textMuted)),
                      if (item.isRecommended) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(border: Border.all(color: AppColors.neonCyan, width: 1)),
                          child: Text('RECOMENDADO', style: AppTypography.mono(fontSize: 8, color: AppColors.neonCyan)),
                        ),
                      ],
                      if (!item.isActive) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Text('(inactivo)', style: AppTypography.mono(fontSize: 10, color: AppColors.textMuted)),
                      ],
                    ],
                  ),
                  if (item.description != null && item.description!.isNotEmpty)
                    Text(item.description!, style: AppTypography.sans(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Expanded(child: Text(item.displayPrice(), style: AppTypography.mono(fontSize: 12, color: AppColors.textPrimary))),
            InkWell(
              onTap: () => context.read<PriceCatalogStore>().updateItem(item.id!, {...item.toCreateJson(), 'is_active': !item.isActive}),
              child: Icon(item.isActive ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 16, color: AppColors.textMuted),
            ),
            const SizedBox(width: AppSpacing.md),
            InkWell(onTap: () => _handleDelete(item), child: const Icon(Icons.delete_outline, size: 16, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// Diálogo simple de alta/edición de un ítem del catálogo.
class _PriceItemEditorDialog extends StatefulWidget {
  final PriceCatalogItem? initial;
  const _PriceItemEditorDialog({this.initial});

  @override
  State<_PriceItemEditorDialog> createState() => _PriceItemEditorDialogState();
}

class _PriceItemEditorDialogState extends State<_PriceItemEditorDialog> {
  late final _category = TextEditingController(text: widget.initial?.category ?? '');
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _description = TextEditingController(text: widget.initial?.description ?? '');
  late final _priceMin = TextEditingController(text: widget.initial?.priceMin.toString() ?? '0');
  late final _priceMax = TextEditingController(text: widget.initial?.priceMax?.toString() ?? '');
  late final _recurringPriceMin = TextEditingController(text: widget.initial?.recurringPriceMin?.toString() ?? '');
  late final _recurringLabel = TextEditingController(text: widget.initial?.recurringLabel ?? '/mes');
  late final _includes = TextEditingController(text: widget.initial?.includes.join('\n') ?? '');
  late final _excludes = TextEditingController(text: widget.initial?.excludes.join('\n') ?? '');
  late final _minQuantity = TextEditingController(text: widget.initial?.minQuantity?.toString() ?? '');
  late final _maxQuantity = TextEditingController(text: widget.initial?.maxQuantity?.toString() ?? '');
  late final _quantityUnit = TextEditingController(text: widget.initial?.quantityUnit ?? 'fotos');
  late bool _isRecommended = widget.initial?.isRecommended ?? false;
  late bool _isQuantityBased = widget.initial?.isQuantityBased ?? false;

  @override
  void dispose() {
    for (final c in [_category, _name, _description, _priceMin, _priceMax, _recurringPriceMin, _recurringLabel, _includes, _excludes, _minQuantity, _maxQuantity, _quantityUnit]) {
      c.dispose();
    }
    super.dispose();
  }

  static List<String> _splitLines(String text) => text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  void _save() {
    if (_category.text.trim().isEmpty || _name.text.trim().isEmpty) return;
    final data = {
      'category': _category.text.trim(),
      'name': _name.text.trim(),
      'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      'price_min': double.tryParse(_priceMin.text) ?? 0,
      'price_max': double.tryParse(_priceMax.text),
      'recurring_price_min': double.tryParse(_recurringPriceMin.text),
      'recurring_price_max': null,
      'recurring_label': _recurringPriceMin.text.trim().isEmpty ? null : _recurringLabel.text.trim(),
      'includes': _splitLines(_includes.text),
      'excludes': _splitLines(_excludes.text),
      'is_quantity_based': _isQuantityBased,
      'min_quantity': _isQuantityBased ? int.tryParse(_minQuantity.text) : null,
      'max_quantity': _isQuantityBased ? int.tryParse(_maxQuantity.text) : null,
      'quantity_unit': _isQuantityBased && _quantityUnit.text.trim().isNotEmpty ? _quantityUnit.text.trim() : null,
      'is_recommended': _isRecommended,
      'is_active': widget.initial?.isActive ?? true,
      'order': widget.initial?.order ?? 0,
    };
    final store = context.read<PriceCatalogStore>();
    if (widget.initial?.id == null) {
      store.createItem(data);
    } else {
      store.updateItem(widget.initial!.id!, data);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surfaceBlock,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.neonRed, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: SizedBox(
          width: 460,
          height: MediaQuery.sizeOf(context).height * 0.85,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.initial == null ? 'NUEVO ÍTEM' : 'EDITAR ÍTEM', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.lg),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _f('Categoría', _category),
                      _f('Nombre', _name),
                      _f('Descripción (opcional)', _description),
                      InkWell(
                        onTap: () => setState(() => _isQuantityBased = !_isQuantityBased),
                        child: Row(children: [
                          Checkbox(value: _isQuantityBased, onChanged: (v) => setState(() => _isQuantityBased = v ?? false), activeColor: AppColors.neonRed),
                          Expanded(child: Text('Precio por cantidad (ej. fotos) — interpola entre cantidad mín. y máx.', style: AppTypography.sans(fontSize: 12))),
                        ]),
                      ),
                      if (_isQuantityBased)
                        Row(children: [
                          Expanded(child: _f('Cantidad mínima', _minQuantity, keyboardType: TextInputType.number)),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(child: _f('Cantidad máxima', _maxQuantity, keyboardType: TextInputType.number)),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(child: _f('Unidad', _quantityUnit)),
                        ]),
                      Row(children: [
                        Expanded(child: _f(_isQuantityBased ? 'Precio a cantidad mínima' : 'Precio mínimo', _priceMin, keyboardType: TextInputType.number)),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: _f(_isQuantityBased ? 'Precio a cantidad máxima' : 'Precio máximo (opcional)', _priceMax, keyboardType: TextInputType.number)),
                      ]),
                      Row(children: [
                        Expanded(child: _f('Recurrente (opcional)', _recurringPriceMin, keyboardType: TextInputType.number)),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: _f('Etiqueta (/mes, /año)', _recurringLabel)),
                      ]),
                      _f('Qué incluye (una línea por punto)', _includes, maxLines: 5),
                      _f('Qué NO incluye (una línea por punto)', _excludes, maxLines: 4),
                      InkWell(
                        onTap: () => setState(() => _isRecommended = !_isRecommended),
                        child: Row(children: [
                          Checkbox(value: _isRecommended, onChanged: (v) => setState(() => _isRecommended = v ?? false), activeColor: AppColors.neonRed),
                          Text('Recomendado', style: AppTypography.sans(fontSize: 12)),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('CANCELAR', style: AppTypography.mono(fontSize: 12))),
                  const SizedBox(width: AppSpacing.sm),
                  ElevatedButton(onPressed: _save, child: const Text('GUARDAR')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _f(String label, TextEditingController c, {TextInputType? keyboardType, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.label()),
          const SizedBox(height: AppSpacing.xs),
          TextField(controller: c, keyboardType: keyboardType, maxLines: maxLines, style: AppTypography.sans(fontSize: 13)),
        ],
      ),
    );
  }
}
