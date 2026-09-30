import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/payment.dart';
import '../../state/payment_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Tabla de pagos reales — a diferencia del resto del formulario de
/// Project/Client, cada fila persiste de inmediato (crear/editar/borrar
/// llama a PaymentStore al tiro), porque Payment es su propia tabla con
/// id propio, no un campo embebido que se guarda junto con el resto.
class PaymentsTable extends StatelessWidget {
  final List<Payment> payments;
  final int clientId;
  final int? projectId;

  const PaymentsTable({super.key, required this.payments, required this.clientId, this.projectId});

  void _add(BuildContext context) {
    context.read<PaymentStore>().createPayment(Payment(clientId: clientId, projectId: projectId).toCreateJson());
  }

  void _update(BuildContext context, Payment payment) {
    if (payment.id == null) return;
    context.read<PaymentStore>().updatePayment(payment.id!, payment.toCreateJson());
  }

  void _delete(BuildContext context, Payment payment) {
    if (payment.id == null) return;
    context.read<PaymentStore>().deletePayment(payment.id!);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
          child: Row(
            children: [
              _headCell('FECHA'),
              _headCell('CONCEPTO'),
              _headCell('MONTO'),
              _headCell('ESTADO'),
              const SizedBox(width: 32),
            ],
          ),
        ),
        for (final payment in payments) _row(context, payment),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: () => _add(context),
          icon: const Icon(Icons.add, size: 15),
          label: Text('AGREGAR PAGO', style: AppTypography.mono(fontSize: 11)),
        ),
      ],
    );
  }

  Widget _headCell(String label) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Text(label, style: AppTypography.mono(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 1)),
        ),
      );

  Widget _row(BuildContext context, Payment payment) {
    final (border, fg) = AppColors.statusPillColors(payment.status == 'pagado' ? 'Live' : 'Deprecated');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1))),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              initialValue: payment.date != null ? payment.date!.toIso8601String().split('T').first : '',
              style: AppTypography.sans(fontSize: 12),
              decoration: const InputDecoration(hintText: 'AAAA-MM-DD', border: InputBorder.none, isDense: true),
              onChanged: (v) {
                payment.date = DateTime.tryParse(v);
                _update(context, payment);
              },
            ),
          ),
          Expanded(
            child: TextFormField(
              initialValue: payment.label ?? '',
              style: AppTypography.sans(fontSize: 12),
              decoration: const InputDecoration(hintText: 'Pago inicial…', border: InputBorder.none, isDense: true),
              onChanged: (v) {
                payment.label = v;
                _update(context, payment);
              },
            ),
          ),
          Expanded(
            child: TextFormField(
              initialValue: payment.amount.toStringAsFixed(0),
              keyboardType: TextInputType.number,
              style: AppTypography.sans(fontSize: 12),
              decoration: const InputDecoration(hintText: r'$0.00', border: InputBorder.none, isDense: true),
              onChanged: (v) {
                payment.amount = double.tryParse(v) ?? payment.amount;
                _update(context, payment);
              },
            ),
          ),
          Expanded(
            child: DropdownButtonFormField<String>(
              value: payment.status,
              isDense: true,
              decoration: const InputDecoration(border: InputBorder.none),
              items: kPaymentStatuses
                  .map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase(), style: AppTypography.mono(fontSize: 10, color: fg))))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                payment.status = v;
                _update(context, payment);
              },
              dropdownColor: AppColors.surfaceBlockAlt,
              style: AppTypography.mono(fontSize: 10, color: fg),
              icon: Icon(Icons.expand_more, size: 14, color: border),
            ),
          ),
          SizedBox(
            width: 32,
            child: InkWell(
              onTap: () => _delete(context, payment),
              child: const Icon(Icons.close, size: 14, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
