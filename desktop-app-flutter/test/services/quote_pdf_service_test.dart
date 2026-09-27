import 'package:flutter_test/flutter_test.dart';
import 'package:hatchway_desktop/models/quote.dart';
import 'package:hatchway_desktop/services/quote_pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('buildQuotePdf genera bytes de un PDF válido con ítems y totales recurrentes mixtos', () async {
    final quote = Quote(
      id: 7,
      status: 'pendiente',
      createdAt: DateTime(2026, 1, 15),
      clientName: 'Ana Pérez',
      clientBusiness: 'Café Luna',
      clientContact: 'ana@cafeluna.com',
      problemDescription: 'Necesita un sistema POS para su cafetería.',
      categories: const ['Sistemas a medida'],
      budgetRange: r'$5,000 - $15,000',
      lineItems: [
        QuoteLineItem(
          name: 'Sitio con funcionalidad',
          category: 'Páginas web',
          price: 12000,
          includes: const ['Todo lo del Sitio vitrina', 'Panel básico para actualizar contenido'],
          excludes: const ['Login de usuarios', 'Pagos en línea'],
        ),
        QuoteLineItem(name: 'Sesión fotografica básica (18 fotos)', category: 'Fotografía', price: 76, quantity: 18),
        QuoteLineItem(name: 'Hosting mensual', category: 'Mantenimiento', price: 0, recurringPrice: 300, recurringLabel: '/mes'),
        QuoteLineItem(name: 'Dominio', category: 'Dominio', price: 0, recurringPrice: 250, recurringLabel: '/año'),
      ],
      total: 13368,
      recurringTotal: 550,
    );

    final bytes = await QuotePdfService.buildQuotePdf(quote);

    expect(bytes.length, greaterThan(1000));
    // Todo PDF válido empieza con la firma "%PDF-".
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
