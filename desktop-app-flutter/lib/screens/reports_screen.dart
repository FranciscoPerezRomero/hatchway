import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/client_store.dart';
import '../state/payment_store.dart';
import '../state/post_store.dart';
import '../state/project_store.dart';
import '../state/quote_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Panel de solo lectura — todo calculado en Dart a partir de los stores
/// ya cargados (Project/Quote/Post/Client/Payment). Sin endpoint de
/// agregación nuevo en el backend, sin librería de gráficas: reutiliza el
/// mismo estilo de tarjeta/barra que ya usa el resto de la app.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectStore>().projects;
    final quotes = context.watch<QuoteStore>().quotes;
    final posts = context.watch<PostStore>().posts;
    final clients = context.watch<ClientStore>().clients;
    final payments = context.watch<PaymentStore>().payments;

    final published = projects.where((p) => p.isPublished).length;
    final publishedPosts = posts.where((p) => p.isPublished).length;

    final byStatus = <String, int>{};
    final valueByStatus = <String, double>{};
    for (final q in quotes) {
      byStatus[q.status] = (byStatus[q.status] ?? 0) + 1;
      valueByStatus[q.status] = (valueByStatus[q.status] ?? 0) + (q.total ?? 0);
    }
    final aceptadas = byStatus['aceptada'] ?? 0;
    final conversionRate = quotes.isEmpty ? 0.0 : (aceptadas / quotes.length) * 100;

    final totalPagado = payments.where((p) => p.status == 'pagado').fold(0.0, (sum, p) => sum + p.amount);
    final totalPendiente = payments.where((p) => p.status == 'pendiente').fold(0.0, (sum, p) => sum + p.amount);

    final paidByClient = <int, double>{};
    for (final p in payments.where((p) => p.status == 'pagado')) {
      paidByClient[p.clientId] = (paidByClient[p.clientId] ?? 0) + p.amount;
    }
    final topClients = paidByClient.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // Pagos del módulo Sellos (Sellify) — se distinguen por traer
    // sellify_negocio_id; antes no se veían porque el backend no mandaba
    // ese campo en /api/payments.
    final pagosSellos = payments.where((p) => p.sellifyNegocioId != null).toList();
    final totalPagadoSellos = pagosSellos.where((p) => p.status == 'pagado').fold(0.0, (sum, p) => sum + p.amount);
    final totalPendienteSellos = pagosSellos.where((p) => p.status == 'pendiente').fold(0.0, (sum, p) => sum + p.amount);
    final paidByClientSellos = <int, double>{};
    for (final p in pagosSellos.where((p) => p.status == 'pagado')) {
      paidByClientSellos[p.clientId] = (paidByClientSellos[p.clientId] ?? 0) + p.amount;
    }
    final topNegocios = paidByClientSellos.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxxl),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 64, height: 4, color: AppColors.neonRed, margin: const EdgeInsets.only(bottom: AppSpacing.sm)),
            Text('REPORTES', style: AppTypography.display(fontSize: 32)),
            const SizedBox(height: AppSpacing.xxxl),
            _section('RESUMEN', Row(
              children: [
                Expanded(child: _metricCard('PROYECTOS', '${projects.length}', AppColors.neonCyan)),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: _metricCard('PUBLICADOS', '$published', AppColors.neonGreen)),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: _metricCard('COTIZACIONES', '${quotes.length}', AppColors.neonAmber)),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: _metricCard('CLIENTES', '${clients.length}', AppColors.neonMagenta)),
              ],
            )),
            _section('COTIZACIONES', Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final status in ['pendiente', 'aceptada', 'rechazada'])
                  _barRow(status.toUpperCase(), byStatus[status] ?? 0, quotes.length, _statusColor(status)),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(child: _metricCard('VALOR COTIZADO', '\$${quotes.fold(0.0, (sum, q) => sum + (q.total ?? 0)).toStringAsFixed(0)}', AppColors.textSecondary)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: _metricCard('VALOR ACEPTADO', '\$${(valueByStatus['aceptada'] ?? 0).toStringAsFixed(0)}', AppColors.neonGreen)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: _metricCard('TASA DE CONVERSIÓN', '${conversionRate.toStringAsFixed(0)}%', AppColors.neonRed)),
                  ],
                ),
              ],
            )),
            _section('INGRESOS', Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _metricCard('TOTAL PAGADO', '\$${totalPagado.toStringAsFixed(0)}', AppColors.neonGreen)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: _metricCard('TOTAL PENDIENTE', '\$${totalPendiente.toStringAsFixed(0)}', AppColors.neonAmber)),
                  ],
                ),
                if (topClients.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text('TOP CLIENTES POR MONTO PAGADO', style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
                  const SizedBox(height: AppSpacing.sm),
                  for (final entry in topClients.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        children: [
                          Expanded(child: Text(_clientName(clients, entry.key), style: AppTypography.sans(fontSize: 13))),
                          Text('\$${entry.value.toStringAsFixed(0)}', style: AppTypography.mono(fontSize: 12, color: AppColors.neonGreen)),
                        ],
                      ),
                    ),
                ],
              ],
            )),
            _section('SELLOS (SELLITO)', Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _metricCard('TOTAL PAGADO', '\$${totalPagadoSellos.toStringAsFixed(0)}', AppColors.neonGreen)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: _metricCard('TOTAL PENDIENTE', '\$${totalPendienteSellos.toStringAsFixed(0)}', AppColors.neonAmber)),
                  ],
                ),
                if (topNegocios.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text('TOP NEGOCIOS POR MONTO PAGADO', style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
                  const SizedBox(height: AppSpacing.sm),
                  for (final entry in topNegocios.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        children: [
                          Expanded(child: Text(_clientName(clients, entry.key), style: AppTypography.sans(fontSize: 13))),
                          Text('\$${entry.value.toStringAsFixed(0)}', style: AppTypography.mono(fontSize: 12, color: AppColors.neonGreen)),
                        ],
                      ),
                    ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text('// no_hay_pagos_de_sellos_registrados()', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
                  ),
              ],
            )),
            _section('BLOG', Row(
              children: [
                Expanded(child: _metricCard('POSTS TOTALES', '${posts.length}', AppColors.neonCyan)),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: _metricCard('PUBLICADOS', '$publishedPosts', AppColors.neonGreen)),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: _metricCard('BORRADORES', '${posts.length - publishedPosts}', AppColors.textMuted)),
              ],
            )),
          ],
        ),
      ),
    );
  }

  String _clientName(List clients, int id) {
    for (final c in clients) {
      if (c.id == id) return c.name as String;
    }
    return 'Cliente #$id';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'aceptada':
        return AppColors.neonGreen;
      case 'rechazada':
        return AppColors.neonRed;
      default:
        return AppColors.neonAmber;
    }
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

  Widget _metricCard(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border(left: BorderSide(color: accent, width: 3))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: AppTypography.display(fontSize: 22)),
        ],
      ),
    );
  }

  Widget _barRow(String label, int count, int total, Color color) {
    final fraction = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary))),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                children: [
                  Container(height: 18, color: AppColors.surfaceBlockAlt),
                  Container(height: 18, width: constraints.maxWidth * fraction, color: color),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(width: 28, child: Text('$count', style: AppTypography.mono(fontSize: 12, color: AppColors.textPrimary))),
        ],
      ),
    );
  }
}
