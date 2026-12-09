import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/client.dart';
import '../models/project.dart';
import '../models/sellify_negocio.dart';
import '../state/client_store.dart';
import '../state/payment_store.dart';
import '../state/project_store.dart';
import '../state/sellify_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/project_form/payments_table.dart';

/// Ficha de cliente: datos de contacto, proyectos vinculados (solo lectura),
/// negocios de Sellos (Sellito) y pagos (persistencia inmediata, ver
/// PaymentsTable).
class ClientDetailScreen extends StatefulWidget {
  final Client? initial;
  final VoidCallback onBack;
  final ValueChanged<Project> onOpenProject;
  final ValueChanged<String> onOpenSello;

  const ClientDetailScreen({super.key, this.initial, required this.onBack, required this.onOpenProject, required this.onOpenSello});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  bool _saving = false;

  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _company = TextEditingController(text: widget.initial?.company ?? '');
  late final _email = TextEditingController(text: widget.initial?.email ?? '');
  late final _phone = TextEditingController(text: widget.initial?.phone ?? '');
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PaymentStore>().fetchPayments();
      context.read<SellifyStore>().fetchNegocios();
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _company, _email, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  static String? _emptyToNull(String v) => v.trim().isEmpty ? null : v.trim();

  Future<void> _handleSave() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final store = context.read<ClientStore>();
    final payload = {
      'name': _name.text.trim(),
      'company': _emptyToNull(_company.text),
      'email': _emptyToNull(_email.text),
      'phone': _emptyToNull(_phone.text),
      'notes': _emptyToNull(_notes.text),
    };
    if (widget.initial?.id == null) {
      final created = await store.createClient(payload);
      if (mounted) setState(() => _saving = false);
      if (created != null && mounted) widget.onBack();
    } else {
      await store.updateClient(widget.initial!.id!, payload);
      if (mounted) setState(() => _saving = false);
    }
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
                Expanded(child: _datosColumn()),
                const SizedBox(width: AppSpacing.xxl),
                Expanded(flex: 2, child: _actividadColumn()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    final title = _name.text.trim().isNotEmpty ? _name.text.trim() : 'NUEVO CLIENTE';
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
          Container(
            decoration: BoxDecoration(boxShadow: AppColors.hardShadow(offset: 4)),
            child: ElevatedButton(
              onPressed: _saving ? null : _handleSave,
              child: Text(_saving ? 'GUARDANDO…' : '▸ GUARDAR CLIENTE'),
            ),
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

  Widget _datosColumn() {
    return _section('DATOS DEL CLIENTE', Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _field('Nombre *', TextFormField(controller: _name, style: AppTypography.sans(fontSize: 13), onChanged: (_) => setState(() {}))),
        _field('Empresa', TextFormField(controller: _company, style: AppTypography.sans(fontSize: 13))),
        _field('Email', TextFormField(controller: _email, style: AppTypography.sans(fontSize: 13))),
        _field('Teléfono', TextFormField(controller: _phone, style: AppTypography.sans(fontSize: 13))),
        _field('Notas', TextFormField(controller: _notes, maxLines: 4, style: AppTypography.sans(fontSize: 13))),
      ],
    ));
  }

  Widget _actividadColumn() {
    if (widget.initial?.id == null) {
      return _section('ACTIVIDAD', Text('// guarda el cliente para ver proyectos y pagos', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)));
    }
    final clientId = widget.initial!.id!;
    final projects = context.watch<ProjectStore>().projects.where((p) => p.clientId == clientId).toList();
    final sellos = context.watch<SellifyStore>().negocios.where((n) => n.client.id == clientId).toList();
    final payments = context.watch<PaymentStore>().forClient(clientId);
    final paid = payments.where((p) => p.status == 'pagado').fold(0.0, (sum, p) => sum + p.amount);
    final pending = payments.where((p) => p.status == 'pendiente').fold(0.0, (sum, p) => sum + p.amount);

    return Column(
      children: [
        _section('PROYECTOS VINCULADOS', projects.isEmpty
            ? Text('// sin_proyectos_vinculados()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted))
            : Column(
                children: [
                  for (final p in projects)
                    InkWell(
                      onTap: () => widget.onOpenProject(p),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1))),
                        child: Row(children: [
                          Expanded(child: Text(p.title, style: AppTypography.sans(fontSize: 13, fontWeight: FontWeight.w600))),
                          const Icon(Icons.arrow_forward, size: 14, color: AppColors.textMuted),
                        ]),
                      ),
                    ),
                ],
              )),
        _section('SELLOS', sellos.isEmpty
            ? Text('// sin_negocios_de_sellos()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted))
            : Column(
                children: [
                  for (final n in sellos)
                    InkWell(
                      onTap: () => widget.onOpenSello(n.slug),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1))),
                        child: Row(children: [
                          Expanded(child: Text(n.nombre, style: AppTypography.sans(fontSize: 13, fontWeight: FontWeight.w600))),
                          Text(n.estado.label, style: AppTypography.mono(fontSize: 10, color: AppColors.sellifyEstadoColors(n.estado.label).$2)),
                          const SizedBox(width: AppSpacing.sm),
                          const Icon(Icons.arrow_forward, size: 14, color: AppColors.textMuted),
                        ]),
                      ),
                    ),
                ],
              )),
        _section('PAGOS', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: _metricCard('PAGADO', paid == 0 ? '—' : '\$${paid.toStringAsFixed(0)}', AppColors.neonGreen)),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _metricCard('PENDIENTE', pending == 0 ? '—' : '\$${pending.toStringAsFixed(0)}', AppColors.neonAmber)),
            ]),
            const SizedBox(height: AppSpacing.xl),
            PaymentsTable(payments: payments, clientId: clientId),
          ],
        )),
      ],
    );
  }

  Widget _metricCard(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(color: AppColors.surfaceBlock.withValues(alpha: 0.4), border: Border(left: BorderSide(color: accent, width: 3))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: AppTypography.display(fontSize: 24)),
        ],
      ),
    );
  }
}
