const List<String> kQuoteStatuses = ['pendiente', 'aceptada', 'rechazada'];

const List<String> kQuoteCategories = [
  'Desarrollo web',
  'Diseño gráfico',
  'Servicio a equipos',
  'Sistemas a medida',
  'No estoy seguro',
];

const List<String> kBudgetRanges = [
  r'$1,000 - $5,000',
  r'$5,000 - $15,000',
  r'$15,000 - $30,000',
  r'Más de $30,000',
];

/// Snapshot congelado de un ítem al momento de agregarlo a la cotización —
/// no es una referencia viva al catálogo, así que editar el catálogo
/// después nunca cambia una cotización ya guardada.
class QuoteLineItem {
  int? catalogItemId;
  String name;
  String category;
  double price;
  double? recurringPrice;
  String? recurringLabel;
  int quantity;

  /// Desglose congelado al momento de agregar el ítem — editar el
  /// catálogo después no altera cotizaciones ya guardadas.
  List<String> includes;
  List<String> excludes;

  QuoteLineItem({
    this.catalogItemId,
    required this.name,
    required this.category,
    required this.price,
    this.recurringPrice,
    this.recurringLabel,
    this.quantity = 1,
    List<String>? includes,
    List<String>? excludes,
  })  : includes = includes ?? [],
        excludes = excludes ?? [];

  factory QuoteLineItem.fromJson(Map<String, dynamic> j) => QuoteLineItem(
        catalogItemId: j['catalog_item_id'] as int?,
        name: j['name'] as String? ?? '',
        category: j['category'] as String? ?? '',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        recurringPrice: (j['recurring_price'] as num?)?.toDouble(),
        recurringLabel: j['recurring_label'] as String?,
        quantity: j['quantity'] as int? ?? 1,
        includes: (j['includes'] as List?)?.cast<String>() ?? [],
        excludes: (j['excludes'] as List?)?.cast<String>() ?? [],
      );

  Map<String, dynamic> toJson() => {
        'catalog_item_id': catalogItemId,
        'name': name,
        'category': category,
        'price': price,
        'recurring_price': recurringPrice,
        'recurring_label': recurringLabel,
        'quantity': quantity,
        'includes': includes,
        'excludes': excludes,
      };
}

class Quote {
  int? id;
  DateTime? createdAt;
  DateTime? updatedAt;

  String status;
  String? clientName;
  String? clientBusiness;
  String? clientContact;
  String? problemDescription;
  List<String> categories;
  String? budgetRange;

  List<QuoteLineItem> lineItems;
  double? total;
  double? recurringTotal;

  String? notes;
  int? convertedProjectId;

  Quote({
    this.id,
    this.createdAt,
    this.updatedAt,
    this.status = 'pendiente',
    this.clientName,
    this.clientBusiness,
    this.clientContact,
    this.problemDescription,
    List<String>? categories,
    this.budgetRange,
    List<QuoteLineItem>? lineItems,
    this.total,
    this.recurringTotal,
    this.notes,
    this.convertedProjectId,
  })  : categories = categories ?? [],
        lineItems = lineItems ?? [];

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
        id: j['id'] as int?,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'] as String) : null,
        updatedAt: j['updated_at'] != null ? DateTime.tryParse(j['updated_at'] as String) : null,
        status: j['status'] as String? ?? 'pendiente',
        clientName: j['client_name'] as String?,
        clientBusiness: j['client_business'] as String?,
        clientContact: j['client_contact'] as String?,
        problemDescription: j['problem_description'] as String?,
        categories: (j['categories'] as List? ?? []).cast<String>(),
        budgetRange: j['budget_range'] as String?,
        lineItems: ((j['line_items'] as List?) ?? []).map((e) => QuoteLineItem.fromJson(e as Map<String, dynamic>)).toList(),
        total: (j['total'] as num?)?.toDouble(),
        recurringTotal: (j['recurring_total'] as num?)?.toDouble(),
        notes: j['notes'] as String?,
        convertedProjectId: j['converted_project_id'] as int?,
      );

  Map<String, dynamic> toCreateJson() => {
        'status': status,
        'client_name': clientName,
        'client_business': clientBusiness,
        'client_contact': clientContact,
        'problem_description': problemDescription,
        'categories': categories,
        'budget_range': budgetRange,
        'line_items': lineItems.map((li) => li.toJson()).toList(),
        'total': total,
        'recurring_total': recurringTotal,
        'notes': notes,
        'converted_project_id': convertedProjectId,
      };
}
