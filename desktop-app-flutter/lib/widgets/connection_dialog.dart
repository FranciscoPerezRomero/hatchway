import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../api/api_config.dart';
import '../services/api_key_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Pide/renueva la API key — en el primer arranque (no hay llave guardada)
/// o cuando el servidor responde 401 (llave vencida/incorrecta). Valida
/// contra un endpoint real antes de guardar, nunca guarda a ciegas.
class ConnectionDialog extends StatefulWidget {
  const ConnectionDialog({super.key});

  @override
  State<ConnectionDialog> createState() => _ConnectionDialogState();
}

class _ConnectionDialogState extends State<ConnectionDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;
  bool _validating = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _validateAndSave() async {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Pega la API key del servidor.');
      return;
    }
    setState(() {
      _validating = true;
      _error = null;
    });

    try {
      // Dio "crudo" a propósito — no pasa por buildDio()/el interceptor
      // global, así un intento fallido aquí no dispara otra vez este mismo
      // diálogo mientras ya está abierto.
      final testDio = Dio(BaseOptions(baseUrl: apiBaseUrl, connectTimeout: const Duration(seconds: 10)));
      testDio.options.headers['X-API-Key'] = value;
      await testDio.get('/api/clients/');
      await ApiKeyStore.save(value);
      if (mounted) Navigator.of(context).pop(true);
      return;
    } on DioException catch (e) {
      setState(() {
        _error = e.response?.statusCode == 401 ? 'Llave incorrecta.' : 'No se pudo conectar al servidor. Revisa tu conexión.';
      });
    } finally {
      if (mounted) setState(() => _validating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: AppColors.surfaceBlock,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.neonRed, width: 1.5)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CONEXIÓN', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Hatchway necesita la API key del servidor para funcionar. Pídesela al administrador si no la tienes.',
                  style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('API KEY', style: AppTypography.label()),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: _controller,
                  obscureText: _obscure,
                  autofocus: true,
                  style: AppTypography.mono(fontSize: 13, color: AppColors.textPrimary),
                  onSubmitted: (_) => _validateAndSave(),
                  decoration: InputDecoration(
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18, color: AppColors.textMuted),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_error!, style: AppTypography.mono(fontSize: 11, color: AppColors.neonRed)),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _validating ? null : () => Navigator.of(context).pop(false),
                      child: Text('CANCELAR', style: AppTypography.mono(fontSize: 12)),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      decoration: BoxDecoration(boxShadow: AppColors.hardShadow(offset: 4)),
                      child: ElevatedButton(
                        onPressed: _validating ? null : _validateAndSave,
                        child: Text(_validating ? 'VALIDANDO…' : '▸ GUARDAR'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
