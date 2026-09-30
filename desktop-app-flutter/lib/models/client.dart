class Client {
  int? id;
  DateTime? createdAt;
  DateTime? updatedAt;

  String name;
  String? company;
  String? email;
  String? phone;
  String? notes;

  Client({
    this.id,
    this.createdAt,
    this.updatedAt,
    this.name = '',
    this.company,
    this.email,
    this.phone,
    this.notes,
  });

  factory Client.fromJson(Map<String, dynamic> j) => Client(
        id: j['id'] as int?,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'] as String) : null,
        updatedAt: j['updated_at'] != null ? DateTime.tryParse(j['updated_at'] as String) : null,
        name: j['name'] as String? ?? '',
        company: j['company'] as String?,
        email: j['email'] as String?,
        phone: j['phone'] as String?,
        notes: j['notes'] as String?,
      );

  Map<String, dynamic> toCreateJson() => {
        'name': name,
        'company': company,
        'email': email,
        'phone': phone,
        'notes': notes,
      };
}
