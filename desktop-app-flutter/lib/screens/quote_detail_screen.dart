import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../models/price_catalog_item.dart';
import '../models/project.dart';
import '../models/quote.dart';
import '../services/quote_pdf_service.dart';
import '../state/price_catalog_store.dart';
import '../state/quote_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Constructor de cotizaciones: datos del cliente, ítems tomados del
/// catálogo (o libres), totales en vivo, y conversión a Project cuando
/// se acepta. Se guarda desde que se crea — "convertir" es un paso aparte.
class QuoteDetailScreen extends StatefulWidget {
  final Quote? initial;
  final VoidCallback onBack;
  final ValueChanged<Project> onConverted;

  const QuoteDetailScreen({super.key, this.initial, required this.onBack, required this.onConverted});

  @override
  State<QuoteDetailScreen> createState() => _QuoteDetailScreenState();
}

class _QuoteDetailScreenState extends State<QuoteDetailScreen> {
  bool _saving = false;
  bool _converting = false;
  final Set<QuoteLineItem> _collapsedBreakdown = {};
  bool _generatingPdf = false;

  late final _clientName = TextEditingController(text: widget.initial?.clientName ?? '');
  late final _clientBusiness = TextEditingController(text: widget.initial?.clientBusiness ?? '');
  late final _clientContact = TextEditingController(text: widget.initial?.clientContact ?? '');
  late final _problemDescription = TextEditingController(text: widget.initial?.problemDescription ?? '');
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');

  final List<String> _categories = [];
  late String? _budgetRange = widget.initial?.budgetRange;
  late String _status = widget.initial?.status ?? 'pendiente';
  final List<QuoteLineItem> _lineItems = [];
  late final List<QuoteLineItem> _initialLineItems = widget.initial?.lineItems
          .map((li) => QuoteLineItem(
                catalogItemId: li.catalogItemId,
                name: li.name,
                category: li.category,
                price: li.price,
                recurringPrice: li.recurringPrice,
                recurringLabel: li.recurringLabel,
                quantity: li.quantity,
                includes: List.of(li.includes),
                excludes: List.of(li.excludes),
              ))
          .toList() ??
      [];
  int? _convertedProjectId;

  @override
  void initState() {
    super.initState();
    _convertedProjectId = widget.initial?.convertedProjectId;
    _categories.addAll(widget.initial?.categories ?? []);
    _lineItems.addAll(_initialLineItems);
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<PriceCatalogStore>().fetchItems());
  }

  @override
  void dispose() {
    for (final c in [_clientName, _clientBusiness, _clientContact, _problemDescription, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _total => _lineItems.fold(0, (sum, li) => sum + li.price * li.quantity);
  double get _recurringTotal => _lineItems.fold(0, (sum, li) => sum + (li.recurringPrice ?? 0) * li.quantity);

  /// Suma recurrente agrupada por periodo (/mes, /año, ...) — los ítems
  /// pueden tener periodos distintos y no deben sumarse bajo una sola
  /// etiqueta (ej. hosting mensual + dominio anual).
  Map<String, double> get _recurringByLabel {
    final map = <String, double>{};
    for (final li in _lineItems) {
      if (li.recurringPrice == null || li.recurringPrice == 0) continue;
      final label = li.recurringLabel ?? '/mes';
      map[label] = (map[label] ?? 0) + li.recurringPrice! * li.quantity;
    }
    return map;
  }

  Map<String, dynamic> _buildPayload() => Quote(
        status: _status,
        clientName: _emptyToNull(_clientName.text),
        clientBusiness: _emptyToNull(_clientBusiness.text),
        clientContact: _emptyToNull(_clientContact.text),
        problemDescription: _emptyToNull(_problemDescription.text),
        categories: _categories,
        budgetRange: _budgetRange,
        lineItems: _lineItems,
        total: _total,
        recurringTotal: _recurringTotal,
        notes: _emptyToNull(_notes.text),
        convertedProjectId: _convertedProjectId,
      ).toCreateJson();

  static String? _emptyToNull(String v) => v.trim().isEmpty ? null : v.trim();

  Future<int?> _save() async {
    setState(() => _saving = true);
    final store = context.read<QuoteStore>();
    final payload = _buildPayload();
    int? id = widget.initial?.id;
    if (id == null) {
      final created = await store.createQuote(payload);
      id = created?.id;
    } else {
      await store.updateQuote(id, payload);
    }
    if (mounted) setState(() => _saving = false);
    return id;
  }

  Future<void> _handleSave() async {
    final id = await _save();
    if (id != null && mounted) widget.onBack();
  }

  Future<void> _handleConvert() async {
    setState(() => _converting = true);
    final store = context.read<QuoteStore>();
    final id = await _save();
    if (id == null) {
      if (mounted) setState(() => _converting = false);
      return;
    }
    final project = await store.convertQuote(id);
    if (!mounted) return;
    setState(() => _converting = false);
    if (project != null) {
      widget.onConverted(project);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo convertir la cotización.')));
    }
  }

  Future<void> _handleGeneratePdf() async {
    if (_lineItems.isEmpty) return;
    setState(() => _generatingPdf = true);
    final id = await _save();
    if (id == null) {
      if (mounted) setState(() => _generatingPdf = false);
      return;
    }
    final quote = Quote(
      id: id,
      status: _status,
      createdAt: widget.initial?.createdAt,
      clientName: _emptyToNull(_clientName.text),
      clientBusiness: _emptyToNull(_clientBusiness.text),
      clientContact: _emptyToNull(_clientContact.text),
      problemDescription: _emptyToNull(_problemDescription.text),
      categories: _categories,
      budgetRange: _budgetRange,
      lineItems: _lineItems,
      total: _total,
      recurringTotal: _recurringTotal,
    );
    final bytes = await QuotePdfService.buildQuotePdf(quote);
    if (!mounted) return;
    setState(() => _generatingPdf = false);
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: 'Cotizacion-COT-${id.toString().padLeft(4, '0')}.pdf');
  }

  /// Agrega un ítem del catálogo a la cotización. Si es de precio por
  /// cantidad (ej. paquetes de fotos), [quantity] trae la cantidad elegida
  /// en el slider del picker y el precio se interpola linealmente entre
  /// priceMin (a minQuantity) y priceMax (a maxQuantity) — luego se
  /// registra como precio unitario × cantidad, para que la lógica de
  /// totales existente (price * quantity) no tenga que cambiar.
  void _addLineItem(PriceCatalogItem item, [int? quantity]) {
    double price = item.priceMin;
    int qty = 1;
    if (item.isQuantityBased && quantity != null && item.minQuantity != null && item.maxQuantity != null && item.priceMax != null) {
      final minQ = item.minQuantity!;
      final maxQ = item.maxQuantity!;
      final total = maxQ == minQ ? item.priceMin : item.priceMin + (item.priceMax! - item.priceMin) * (quantity - minQ) / (maxQ - minQ);
      price = total / quantity;
      qty = quantity;
    }
    setState(() => _lineItems.add(QuoteLineItem(
          catalogItemId: item.id,
          name: item.isQuantityBased ? '${item.name} ($qty ${item.quantityUnit ?? ''})'.trim() : item.name,
          category: item.category,
          price: price,
          quantity: qty,
          recurringPrice: item.recurringPriceMin,
          recurringLabel: item.recurringLabel,
          includes: List.of(item.includes),
          excludes: List.of(item.excludes),
        )));
  }

  void _addCustomLineItem() {
    setState(() => _lineItems.add(QuoteLineItem(name: 'Ítem personalizado', category: 'Extra', price: 0)));
  }

  Future<void> _openCatalogPicker() async {
    final catalog = context.read<PriceCatalogStore>();
    if (catalog.items.isEmpty) await catalog.fetchItems();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (_) => _CatalogPickerDialog(items: catalog.items, onPick: _addLineItem),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildTopBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxxl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _clientColumn()),
                const SizedBox(width: AppSpacing.xxl),
                Expanded(flex: 2, child: _itemsColumn()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    final title = _clientBusiness.text.trim().isNotEmpty ? _clientBusiness.text.trim() : (_clientName.text.trim().isNotEmpty ? _clientName.text.trim() : 'NUEVA COTIZACIÓN');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.xl),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              InkWell(
                onTap: widget.onBack,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: const BoxDecoration(border: Border.fromBorderSide(BorderSide(color: AppColors.borderDim, width: 1.5))),
                  child: Row(children: [
                    const Icon(Icons.arrow_back, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.xs),
                    Text('VOLVER', style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
                  ]),
                ),
              ),
              const SizedBox(width: AppSpacing.xl),
              Text(title.toUpperCase(), style: AppTypography.display(fontSize: 22)),
            ],
          ),
          Row(
            children: [
              Tooltip(
                message: _lineItems.isEmpty ? 'Agrega al menos un ítem para generar el PDF' : '',
                child: OutlinedButton.icon(
                  onPressed: (_lineItems.isEmpty || _generatingPdf) ? null : _handleGeneratePdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                  label: Text(_generatingPdf ? 'GENERANDO…' : '▸ GENERAR PDF', style: AppTypography.mono(fontSize: 11)),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              if (_convertedProjectId == null)
                OutlinedButton(
                  onPressed: _converting ? null : _handleConvert,
                  child: Text(_converting ? 'CONVIRTIENDO…' : '▸ CONVERTIR EN PROYECTO', style: AppTypography.mono(fontSize: 11)),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(border: Border.all(color: AppColors.neonGreen, width: 1.5)),
                  child: Text('✓ CONVERTIDA A PROYECTO', style: AppTypography.mono(fontSize: 11, color: AppColors.neonGreen)),
                ),
              const SizedBox(width: AppSpacing.md),
              Container(
                decoration: BoxDecoration(boxShadow: AppColors.hardShadow(offset: 4)),
                child: ElevatedButton(
                  onPressed: _saving ? null : _handleSave,
                  child: Text(_saving ? 'GUARDANDO…' : '▸ GUARDAR COTIZACIÓN'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section(String title, Widget child) {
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
            child: Text(title, style: AppTypography.sectionTitle()),
          ),
          Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: child),
        ],
      ),
    );
  }

  Widget _field(String label, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppTypography.label()),
          const SizedBox(height: AppSpacing.xs),
          child,
        ]),
      );

  Widget _clientColumn() {
    return Column(
      children: [
        _section('DATOS DEL CLIENTE', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Nombre', TextFormField(controller: _clientName, style: AppTypography.sans(fontSize: 13), onChanged: (_) => setState(() {}))),
            _field('Negocio', TextFormField(controller: _clientBusiness, style: AppTypography.sans(fontSize: 13), onChanged: (_) => setState(() {}))),
            _field('WhatsApp o email', TextFormField(controller: _clientContact, style: AppTypography.sans(fontSize: 13))),
            _field('Cuéntame el problema', TextFormField(controller: _problemDescription, maxLines: 4, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
        _section('¿QUÉ NECESITA?', Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: kQuoteCategories.map((c) {
            final selected = _categories.contains(c);
            return InkWell(
              onTap: () => setState(() => selected ? _categories.remove(c) : _categories.add(c)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? AppColors.neonRed.withValues(alpha: 0.12) : Colors.transparent,
                  border: Border.all(color: selected ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
                ),
                child: Text(c, style: AppTypography.sans(fontSize: 12, color: selected ? AppColors.neonRed : AppColors.textSecondary)),
              ),
            );
          }).toList(),
        )),
        _section('PRESUPUESTO APROXIMADO', Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: kBudgetRanges.map((b) {
            final selected = _budgetRange == b;
            return InkWell(
              onTap: () => setState(() => _budgetRange = selected ? null : b),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? AppColors.neonRed.withValues(alpha: 0.12) : Colors.transparent,
                  border: Border.all(color: selected ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
                ),
                child: Text(b, style: AppTypography.sans(fontSize: 12, color: selected ? AppColors.neonRed : AppColors.textSecondary)),
              ),
            );
          }).toList(),
        )),
        _section('ESTADO Y NOTAS', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Estado', DropdownButtonFormField<String>(
              value: _status,
              items: kQuoteStatuses.map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase()))).toList(),
              onChanged: (v) => setState(() => _status = v ?? 'pendiente'),
              style: AppTypography.sans(fontSize: 13, color: AppColors.textPrimary),
              dropdownColor: AppColors.surfaceBlockAlt,
            )),
            _field('Notas internas — no se envían al cliente', TextFormField(controller: _notes, maxLines: 3, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
      ],
    );
  }

  Widget _itemsColumn() {
    return _section('ÍTEMS DE LA COTIZACIÓN', Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          OutlinedButton.icon(onPressed: _openCatalogPicker, icon: const Icon(Icons.library_add_outlined, size: 15), label: Text('DEL CATÁLOGO', style: AppTypography.mono(fontSize: 11))),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton.icon(onPressed: _addCustomLineItem, icon: const Icon(Icons.edit_note, size: 15), label: Text('ÍTEM LIBRE', style: AppTypography.mono(fontSize: 11))),
        ]),
        const SizedBox(height: AppSpacing.lg),
        if (_lineItems.isEmpty)
          Text('// sin_items_todavia()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted))
        else
          for (int i = 0; i < _lineItems.length; i++) _lineItemRow(i),
        const Divider(color: AppColors.borderDim, height: AppSpacing.xxl),
        _totalsRow(),
      ],
    ));
  }

  Widget _lineItemRow(int i) {
    final item = _lineItems[i];
    final hasBreakdown = item.includes.isNotEmpty || item.excludes.isNotEmpty;
    final collapsed = _collapsedBreakdown.contains(item);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border.all(color: AppColors.borderDim, width: 1)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  initialValue: item.name,
                  style: AppTypography.sans(fontSize: 13, fontWeight: FontWeight.w600),
                  decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                  onChanged: (v) => item.name = v,
                ),
              ),
              SizedBox(
                width: 60,
                child: TextFormField(
                  initialValue: item.quantity.toString(),
                  keyboardType: TextInputType.number,
                  style: AppTypography.mono(fontSize: 12),
                  decoration: const InputDecoration(border: InputBorder.none, isDense: true, prefixText: 'x'),
                  onChanged: (v) => setState(() => item.quantity = int.tryParse(v) ?? 1),
                ),
              ),
              SizedBox(
                width: 100,
                child: TextFormField(
                  initialValue: item.price.toStringAsFixed(0),
                  keyboardType: TextInputType.number,
                  style: AppTypography.mono(fontSize: 12),
                  decoration: const InputDecoration(border: InputBorder.none, isDense: true, prefixText: r'$'),
                  onChanged: (v) => setState(() => item.price = double.tryParse(v) ?? 0),
                ),
              ),
              if (hasBreakdown)
                InkWell(
                  onTap: () => setState(() => collapsed ? _collapsedBreakdown.remove(item) : _collapsedBreakdown.add(item)),
                  child: Icon(collapsed ? Icons.expand_more : Icons.expand_less, size: 16, color: AppColors.textMuted),
                ),
              const SizedBox(width: AppSpacing.sm),
              InkWell(onTap: () => setState(() => _lineItems.removeAt(i)), child: const Icon(Icons.close, size: 15, color: AppColors.textMuted)),
            ],
          ),
          if (hasBreakdown && !collapsed) ...[
            const Divider(color: AppColors.borderDim, height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.includes.isNotEmpty)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('INCLUYE', style: AppTypography.mono(fontSize: 9, color: AppColors.neonGreen, letterSpacing: 0.5)),
                        const SizedBox(height: AppSpacing.xs),
                        for (final line in item.includes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text('✓ $line', style: AppTypography.sans(fontSize: 11, color: AppColors.textSecondary)),
                          ),
                      ],
                    ),
                  ),
                if (item.excludes.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('NO INCLUYE', style: AppTypography.mono(fontSize: 9, color: AppColors.textMuted, letterSpacing: 0.5)),
                        const SizedBox(height: AppSpacing.xs),
                        for (final line in item.excludes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text('✗ $line', style: AppTypography.sans(fontSize: 11, color: AppColors.textMuted)),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _totalsRow() {
    final byLabel = _recurringByLabel;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PAGO ÚNICO', style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
            Text('\$${_total.toStringAsFixed(0)}', style: AppTypography.display(fontSize: 24)),
          ]),
        ),
        if (byLabel.isNotEmpty)
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('RECURRENTE', style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
              // Cada periodo (/mes, /año...) se suma por separado — mezclarlos
              // bajo una sola etiqueta sería incorrecto.
              for (final entry in byLabel.entries)
                Text('\$${entry.value.toStringAsFixed(0)}${entry.key}', style: AppTypography.display(fontSize: 22, color: AppColors.neonGreen)),
            ]),
          ),
      ],
    );
  }
}

class _CatalogPickerDialog extends StatefulWidget {
  final List<PriceCatalogItem> items;
  final void Function(PriceCatalogItem item, int? quantity) onPick;

  const _CatalogPickerDialog({required this.items, required this.onPick});

  @override
  State<_CatalogPickerDialog> createState() => _CatalogPickerDialogState();
}

class _CatalogPickerDialogState extends State<_CatalogPickerDialog> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedCategory;
  late final List<String> _categories;

  @override
  void initState() {
    super.initState();
    final seen = <String>{};
    _categories = [
      for (final item in widget.items)
        if (item.isActive && seen.add(item.category)) item.category,
    ];
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<PriceCatalogItem> get _filtered {
    final q = _query.trim().toLowerCase();
    return widget.items.where((i) {
      if (!i.isActive) return false;
      if (_selectedCategory != null && i.category != _selectedCategory) return false;
      if (q.isEmpty) return true;
      return i.name.toLowerCase().contains(q) || (i.description?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  void _pick(PriceCatalogItem item, [int? quantity]) {
    widget.onPick(item, quantity);
    Navigator.of(context).pop();
  }

  Future<void> _pickWithQuantity(PriceCatalogItem item) async {
    final qty = await showDialog<int>(
      context: context,
      builder: (_) => _QuantityPickerDialog(item: item),
    );
    if (qty != null) _pick(item, qty);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width < 920 ? size.width * 0.92 : 860.0;
    final height = size.height < 760 ? size.height * 0.88 : 680.0;

    final filtered = _filtered;
    final byCategory = <String, List<PriceCatalogItem>>{};
    for (final item in filtered) {
      byCategory.putIfAbsent(item.category, () => []).add(item);
    }

    return Dialog(
      backgroundColor: AppColors.surfaceBlock,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.neonRed, width: 1.5)),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('CATÁLOGO DE PRECIOS', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
                InkWell(onTap: () => Navigator.of(context).pop(), child: const Icon(Icons.close, size: 18, color: AppColors.textSecondary)),
              ]),
            ),
            const Divider(color: AppColors.borderDim, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
              child: TextField(
                controller: _searchController,
                style: AppTypography.sans(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'Buscar un ítem…',
                  prefixIcon: Icon(Icons.search, size: 18, color: AppColors.textMuted),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _categoryChip('TODAS', _selectedCategory == null, () => setState(() => _selectedCategory = null)),
                    for (final c in _categories) _categoryChip(c.toUpperCase(), _selectedCategory == c, () => setState(() => _selectedCategory = _selectedCategory == c ? null : c)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: byCategory.isEmpty
                  ? Center(child: Text('// sin_resultados()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                      children: byCategory.entries.expand((entry) => [
                            Container(
                              margin: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
                              padding: const EdgeInsets.only(left: AppSpacing.sm),
                              decoration: const BoxDecoration(border: Border(left: BorderSide(color: AppColors.neonRed, width: 4))),
                              child: Text(entry.key.toUpperCase(), style: AppTypography.sectionTitle().copyWith(fontSize: 13)),
                            ),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [for (final item in entry.value) _catalogCard(item)],
                            ),
                          ]).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryChip(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.neonRed.withValues(alpha: 0.12) : Colors.transparent,
          border: Border.all(color: selected ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
        ),
        child: Text(label, style: AppTypography.mono(fontSize: 11, color: selected ? AppColors.neonRed : AppColors.textSecondary)),
      ),
    );
  }

  Widget _catalogCard(PriceCatalogItem item) {
    return InkWell(
      onTap: item.isQuantityBased ? () => _pickWithQuantity(item) : () => _pick(item),
      child: Container(
        width: 226,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border.all(color: AppColors.borderDim, width: 1)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.isRecommended)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text('★ RECOMENDADO', style: AppTypography.mono(fontSize: 9, color: AppColors.neonAmber, letterSpacing: 0.5)),
              ),
            Row(children: [
              Expanded(child: Text(item.name, style: AppTypography.sans(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
              if (item.isQuantityBased) const Icon(Icons.tune, size: 14, color: AppColors.textMuted),
            ]),
            if (item.description != null && item.description!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(item.description!, style: AppTypography.sans(fontSize: 11, color: AppColors.textSecondary), maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(item.displayPrice(), style: AppTypography.mono(fontSize: 12, color: AppColors.neonGreen, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/// Slider para elegir cantidad en un ítem de precio por cantidad (ej.
/// paquetes de fotos) — interpola el precio linealmente entre priceMin
/// (a minQuantity) y priceMax (a maxQuantity) y lo muestra en vivo.
class _QuantityPickerDialog extends StatefulWidget {
  final PriceCatalogItem item;
  const _QuantityPickerDialog({required this.item});

  @override
  State<_QuantityPickerDialog> createState() => _QuantityPickerDialogState();
}

class _QuantityPickerDialogState extends State<_QuantityPickerDialog> {
  late int _quantity = widget.item.minQuantity ?? 1;

  double get _interpolatedTotal {
    final item = widget.item;
    final minQ = item.minQuantity!;
    final maxQ = item.maxQuantity!;
    if (maxQ == minQ) return item.priceMin;
    return item.priceMin + (item.priceMax! - item.priceMin) * (_quantity - minQ) / (maxQ - minQ);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final minQ = item.minQuantity!;
    final maxQ = item.maxQuantity!;
    final unit = item.quantityUnit ?? '';

    return Dialog(
      backgroundColor: AppColors.surfaceBlock,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.neonRed, width: 1.5)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name.toUpperCase(), style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.lg),
              Text('$_quantity $unit', style: AppTypography.display(fontSize: 26)),
              Slider(
                value: _quantity.toDouble(),
                min: minQ.toDouble(),
                max: maxQ.toDouble(),
                divisions: maxQ > minQ ? maxQ - minQ : null,
                activeColor: AppColors.neonRed,
                label: '$_quantity $unit',
                onChanged: (v) => setState(() => _quantity = v.round()),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('$minQ $unit', style: AppTypography.mono(fontSize: 10, color: AppColors.textMuted)),
                Text('$maxQ $unit', style: AppTypography.mono(fontSize: 10, color: AppColors.textMuted)),
              ]),
              const SizedBox(height: AppSpacing.lg),
              Text('PRECIO ESTIMADO', style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
              Text('\$${_interpolatedTotal.toStringAsFixed(0)}', style: AppTypography.display(fontSize: 24, color: AppColors.neonGreen)),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('CANCELAR', style: AppTypography.mono(fontSize: 12))),
                  const SizedBox(width: AppSpacing.sm),
                  ElevatedButton(onPressed: () => Navigator.of(context).pop(_quantity), child: const Text('AGREGAR')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
