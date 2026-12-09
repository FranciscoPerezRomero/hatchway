const List<String> kPaymentStatuses = ['pendiente', 'pagado'];

class Payment {
  int? id;
  DateTime? createdAt;

  int clientId;
  int? projectId;
  int? sellifyNegocioId;
  String? label;
  double amount;
  String status;
  DateTime? date;

  Payment({
    this.id,
    this.createdAt,
    required this.clientId,
    this.projectId,
    this.sellifyNegocioId,
    this.label,
    this.amount = 0,
    this.status = 'pendiente',
    this.date,
  });

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
        id: j['id'] as int?,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'] as String) : null,
        clientId: j['client_id'] as int,
        projectId: j['project_id'] as int?,
        sellifyNegocioId: j['sellify_negocio_id'] as int?,
        label: j['label'] as String?,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        status: j['status'] as String? ?? 'pendiente',
        date: j['date'] != null ? DateTime.tryParse(j['date'] as String) : null,
      );

  Map<String, dynamic> toCreateJson() => {
        'client_id': clientId,
        'project_id': projectId,
        'label': label,
        'amount': amount,
        'status': status,
        'date': date?.toIso8601String().split('T').first,
      };
}
