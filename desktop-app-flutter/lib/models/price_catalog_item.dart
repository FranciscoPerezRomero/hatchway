class PriceCatalogItem {
  int? id;
  String category;
  String name;
  String? description;

  double priceMin;
  double? priceMax;

  double? recurringPriceMin;
  double? recurringPriceMax;
  String? recurringLabel;

  /// Desglose de un precio fijo — se copia como snapshot al ítem de la
  /// cotización, así editar el catálogo después no altera cotizaciones
  /// ya creadas.
  List<String> includes;
  List<String> excludes;

  /// Precio variable según cantidad (ej. paquetes de fotos): priceMin es
  /// el precio en minQuantity, priceMax el precio en maxQuantity — la UI
  /// interpola linealmente entre ambos según la cantidad elegida.
  bool isQuantityBased;
  int? minQuantity;
  int? maxQuantity;
  String? quantityUnit;

  bool isRecommended;
  bool isActive;
  int order;

  PriceCatalogItem({
    this.id,
    this.category = '',
    this.name = '',
    this.description,
    this.priceMin = 0,
    this.priceMax,
    this.recurringPriceMin,
    this.recurringPriceMax,
    this.recurringLabel,
    List<String>? includes,
    List<String>? excludes,
    this.isQuantityBased = false,
    this.minQuantity,
    this.maxQuantity,
    this.quantityUnit,
    this.isRecommended = false,
    this.isActive = true,
    this.order = 0,
  })  : includes = includes ?? [],
        excludes = excludes ?? [];

  factory PriceCatalogItem.fromJson(Map<String, dynamic> j) => PriceCatalogItem(
        id: j['id'] as int?,
        category: j['category'] as String? ?? '',
        name: j['name'] as String? ?? '',
        description: j['description'] as String?,
        priceMin: (j['price_min'] as num?)?.toDouble() ?? 0,
        priceMax: (j['price_max'] as num?)?.toDouble(),
        recurringPriceMin: (j['recurring_price_min'] as num?)?.toDouble(),
        recurringPriceMax: (j['recurring_price_max'] as num?)?.toDouble(),
        recurringLabel: j['recurring_label'] as String?,
        includes: (j['includes'] as List?)?.cast<String>() ?? [],
        excludes: (j['excludes'] as List?)?.cast<String>() ?? [],
        isQuantityBased: j['is_quantity_based'] as bool? ?? false,
        minQuantity: j['min_quantity'] as int?,
        maxQuantity: j['max_quantity'] as int?,
        quantityUnit: j['quantity_unit'] as String?,
        isRecommended: j['is_recommended'] as bool? ?? false,
        isActive: j['is_active'] as bool? ?? true,
        order: j['order'] as int? ?? 0,
      );

  Map<String, dynamic> toCreateJson() => {
        'category': category,
        'name': name,
        'description': description,
        'price_min': priceMin,
        'price_max': priceMax,
        'recurring_price_min': recurringPriceMin,
        'recurring_price_max': recurringPriceMax,
        'recurring_label': recurringLabel,
        'includes': includes,
        'excludes': excludes,
        'is_quantity_based': isQuantityBased,
        'min_quantity': minQuantity,
        'max_quantity': maxQuantity,
        'quantity_unit': quantityUnit,
        'is_recommended': isRecommended,
        'is_active': isActive,
        'order': order,
      };

  /// Texto de precio para mostrar en el selector del catálogo.
  String displayPrice() {
    if (isQuantityBased && minQuantity != null) {
      return 'Desde \$${priceMin.toStringAsFixed(0)} ($minQuantity ${quantityUnit ?? ''})'.trim();
    }
    final buffer = StringBuffer();
    if (priceMin > 0 || priceMax != null) {
      buffer.write(priceMax != null && priceMax != priceMin
          ? '\$${priceMin.toStringAsFixed(0)}-\$${priceMax!.toStringAsFixed(0)}'
          : '\$${priceMin.toStringAsFixed(0)}');
    }
    if (recurringPriceMin != null) {
      if (buffer.isNotEmpty) buffer.write(' + ');
      buffer.write(recurringPriceMax != null && recurringPriceMax != recurringPriceMin
          ? '\$${recurringPriceMin!.toStringAsFixed(0)}-\$${recurringPriceMax!.toStringAsFixed(0)}${recurringLabel ?? ''}'
          : '\$${recurringPriceMin!.toStringAsFixed(0)}${recurringLabel ?? ''}');
    }
    return buffer.toString();
  }
}
