import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/client.dart';
import '../models/sellify_negocio.dart';
import '../services/sellify_cartel_service.dart';
import '../state/client_store.dart';
import '../state/sellify_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/slug.dart';
import '../widgets/sellify/emoji_icon_field.dart';
import '../widgets/sellify/recompensas_editor.dart';
import 'sello_cartel_screen.dart';

/// Asistente de alta de un negocio de Sellos (Sellito) — 3 pasos (Cliente,
/// Negocio, Pago opcional) y, tras crear, la pantalla de resultado que
/// entrega credenciales y arranca el cartel — ver FASE_C.md sección 4.
class SelloWizardScreen extends StatefulWidget {
  final VoidCallback onBack;
  final ValueChanged<SellifyNegocio> onFinish;

  const SelloWizardScreen({super.key, required this.onBack, required this.onFinish});

  @override
  State<SelloWizardScreen> createState() => _SelloWizardScreenState();
}

class _SelloWizardScreenState extends State<SelloWizardScreen> {
  int _step = 0;
  bool _submitting = false;
  String? _errorMsg;

  // -- Paso 1: cliente --------------------------------------------------
  bool _nuevoCliente = false;
  int? _clientId;
  final _nuevoNombre = TextEditingController();
  final _nuevoTelefono = TextEditingController();
  final _nuevoEmail = TextEditingController();

  // -- Paso 2: negocio ----------------------------------------------------
  final _nombreNegocio = TextEditingController();
  final _slug = TextEditingController();
  bool _slugLocked = false;
  final _emailDueno = TextEditingController();
  final _precioMensual = TextEditingController();
  final _horasEntreSellos = TextEditingController(text: '4');
  String _plan = 'basico';
  List<Recompensa> _recompensas = const [Recompensa(sellos: 10, premio: '')];
  final _colorPrimario = TextEditingController(text: '#1A1A1A');
  final _colorSecundario = TextEditingController(text: '#FFFFFF');
  final _colorTexto = TextEditingController(text: '#1A1A1A');
  final _iconoSello = TextEditingController();
  final _textoBienvenida = TextEditingController();
  final _legalResponsable = TextEditingController();
  final _legalDomicilio = TextEditingController();
  final _legalContacto = TextEditingController();

  // -- Paso 3: primer pago (opcional) ------------------------------------
  bool _registrarPago = false;
  final _montoPago = TextEditingController();
  final _referenciaPago = TextEditingController();
  String _metodoPago = 'transferencia';
  DateTime? _cubreHasta;

  // -- Resultado ----------------------------------------------------------
  Map<String, dynamic>? _resultado;
  SellifyNegocio? _negocioCreado;
  Timer? _pollTimer;
  int _pollAttempts = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<ClientStore>().fetchClients());
    _nombreNegocio.addListener(_onNombreChanged);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    for (final c in [
      _nuevoNombre,
      _nuevoTelefono,
      _nuevoEmail,
      _nombreNegocio,
      _slug,
      _emailDueno,
      _precioMensual,
      _horasEntreSellos,
      _colorPrimario,
      _colorSecundario,
      _colorTexto,
      _iconoSello,
      _textoBienvenida,
      _legalResponsable,
      _legalDomicilio,
      _legalContacto,
      _montoPago,
      _referenciaPago,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onNombreChanged() {
    if (!_slugLocked) _slug.text = generateSlug(_nombreNegocio.text);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _canContinueStep0() => _nuevoCliente ? _nuevoNombre.text.trim().isNotEmpty : _clientId != null;

  String? _validarPaso2() {
    if (_nombreNegocio.text.trim().isEmpty) return 'Falta el nombre del negocio';
    final slugRegex = RegExp(r'^[a-z0-9]([a-z0-9-]{0,40}[a-z0-9])?$');
    if (!slugRegex.hasMatch(_slug.text)) return 'El slug no es válido (minúsculas, números y guiones, sin empezar/terminar en guion)';
    if (_emailDueno.text.trim().isEmpty) return 'Falta el correo del dueño';
    if (_recompensas.isEmpty || _recompensas.length > 5) return 'Debe haber entre 1 y 5 recompensas';
    final vistos = <int>{};
    for (final r in _recompensas) {
      if (r.sellos < 1 || r.sellos > 50) return 'Cada recompensa debe estar entre 1 y 50 sellos';
      if (!vistos.add(r.sellos)) return 'Hay recompensas repetidas con el mismo número de sellos';
      if (r.premio.isEmpty || r.premio.length > 80) return 'Cada premio debe tener entre 1 y 80 caracteres';
    }
    if (_precioMensual.text.trim().isEmpty || double.tryParse(_precioMensual.text) == null) return 'Falta el precio mensual';
    return null;
  }

  Map<String, dynamic>? _temaJson() {
    final tema = <String, dynamic>{};
    if (_colorPrimario.text.trim().isNotEmpty) tema['color_primario'] = _colorPrimario.text.trim();
    if (_colorSecundario.text.trim().isNotEmpty) tema['color_secundario'] = _colorSecundario.text.trim();
    if (_colorTexto.text.trim().isNotEmpty) tema['color_texto'] = _colorTexto.text.trim();
    if (_iconoSello.text.trim().isNotEmpty) tema['icono_sello'] = _iconoSello.text.trim();
    if (_textoBienvenida.text.trim().isNotEmpty) tema['texto_bienvenida'] = _textoBienvenida.text.trim();
    return tema.isEmpty ? null : tema;
  }

  Map<String, dynamic>? _datosLegalesJson() {
    final dl = <String, dynamic>{};
    if (_legalResponsable.text.trim().isNotEmpty) dl['responsable'] = _legalResponsable.text.trim();
    if (_legalDomicilio.text.trim().isNotEmpty) dl['domicilio'] = _legalDomicilio.text.trim();
    if (_legalContacto.text.trim().isNotEmpty) dl['contacto'] = _legalContacto.text.trim();
    return dl.isEmpty ? null : dl;
  }

  DateTime _sugerirCubreHasta() {
    final hoy = DateTime.now();
    final mes = hoy.month == 12 ? 1 : hoy.month + 1;
    final anio = hoy.month == 12 ? hoy.year + 1 : hoy.year;
    final ultimoDia = DateTime(anio, mes + 1, 0).day;
    return DateTime(anio, mes, hoy.day > ultimoDia ? ultimoDia : hoy.day);
  }

  Future<void> _pickCubreHasta() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _cubreHasta ?? _sugerirCubreHasta(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _cubreHasta = picked);
  }

  Future<void> _submit() async {
    final error = _validarPaso2();
    if (error != null) {
      setState(() => _errorMsg = error);
      return;
    }
    setState(() {
      _submitting = true;
      _errorMsg = null;
    });

    final body = <String, dynamic>{
      if (!_nuevoCliente) 'client_id': _clientId,
      if (_nuevoCliente)
        'nuevo_cliente': {
          'name': _nuevoNombre.text.trim(),
          if (_nuevoTelefono.text.trim().isNotEmpty) 'phone': _nuevoTelefono.text.trim(),
          if (_nuevoEmail.text.trim().isNotEmpty) 'email': _nuevoEmail.text.trim(),
        },
      'precio_mensual': double.parse(_precioMensual.text),
      'slug': _slug.text.trim(),
      'nombre': _nombreNegocio.text.trim(),
      'email_dueno': _emailDueno.text.trim(),
      'recompensas': [for (final r in _recompensas) r.toJson()],
      'horas_entre_sellos': int.tryParse(_horasEntreSellos.text) ?? 4,
      'plan': _plan,
      if (_temaJson() != null) 'tema': _temaJson(),
      if (_datosLegalesJson() != null) 'datos_legales': _datosLegalesJson(),
    };

    try {
      final resultado = await context.read<SellifyStore>().crearNegocio(body);
      if (!mounted) return;
      final negocio = SellifyNegocio.fromJson(resultado['negocio'] as Map<String, dynamic>);

      if (_registrarPago && _montoPago.text.trim().isNotEmpty) {
        try {
          await context.read<SellifyStore>().registrarPago(negocio.slug, {
            'amount': double.parse(_montoPago.text),
            'date': DateTime.now().toIso8601String().split('T').first,
            'cubre_hasta': (_cubreHasta ?? _sugerirCubreHasta()).toIso8601String().split('T').first,
            'metodo': _metodoPago,
            if (_referenciaPago.text.trim().isNotEmpty) 'referencia': _referenciaPago.text.trim(),
          });
        } catch (_) {
          _toast('El negocio se creó, pero el primer pago no se pudo registrar. Regístralo luego desde su ficha.');
        }
      }

      if (!mounted) return;
      setState(() {
        _resultado = resultado;
        _negocioCreado = negocio;
        _submitting = false;
      });
      _iniciarPolling();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMsg = _describeError(e);
      });
    }
  }

  /// Hatchway reenvía los errores de Sellify como `{"detail": {"codigo":
  /// "...", ...}}` (ver FASE_C.md sección 2); los suyos propios como
  /// `{"detail": "texto plano"}`. `DioException.toString()` nunca incluye
  /// el cuerpo de la respuesta, así que hay que leer `response.data`.
  String _describeError(Object e) {
    String? codigo;
    String? texto;
    if (e is DioException) {
      final detail = (e.response?.data is Map) ? (e.response!.data as Map)['detail'] : null;
      if (detail is Map) {
        codigo = detail['codigo'] as String?;
        texto = detail['detail'] as String? ?? detail['mensaje'] as String?;
      } else if (detail is String) {
        texto = detail;
      }
    }
    if (codigo == 'slug_ocupado') return 'Ese slug ya existe en Sellify. Usa "Vincular negocio existente" desde la lista de Sellos.';
    if (codigo == 'datos_invalidos') return 'Sellify rechazó algunos datos. Revisa las recompensas y los campos del negocio.';
    if (texto != null && texto.contains('mal configurado')) return 'Sellify no está configurado correctamente en el servidor (token). Avisa para revisarlo.';
    if (texto != null && texto.contains('no responde')) return 'Sellify no respondió. Intenta de nuevo en un momento.';
    return 'No se pudo crear el negocio. Intenta de nuevo.';
  }

  void _iniciarPolling() {
    if (_negocioCreado == null || _negocioCreado!.certificado == SellifyCertificado.listo) return;
    _pollAttempts = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      _pollAttempts++;
      try {
        final negocio = await context.read<SellifyStore>().refreshNegocio(_negocioCreado!.slug);
        if (negocio != null && mounted) setState(() => _negocioCreado = negocio);
        if (negocio?.certificado == SellifyCertificado.listo || negocio?.certificado == SellifyCertificado.error || _pollAttempts >= 24) {
          timer.cancel();
        }
      } catch (_) {
        if (_pollAttempts >= 24) timer.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_resultado != null && _negocioCreado != null) return _buildResultado();
    return Column(
      children: [
        _buildTopBar(),
        _buildStepIndicator(),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(AppSpacing.xxxl), child: _buildStepContent())),
        _buildNavBar(),
      ],
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.xl),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
      child: Row(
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
          Text('NUEVO NEGOCIO', style: AppTypography.display(fontSize: 22)),
        ],
      ),
    );
  }

  Widget _buildStepIndicator() {
    const labels = ['CLIENTE', 'NEGOCIO', 'PAGO'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.md),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++) ...[
            Icon(Icons.circle, size: 8, color: i <= _step ? AppColors.neonRed : AppColors.borderDim),
            const SizedBox(width: AppSpacing.xs),
            Text('${i + 1}. ${labels[i]}', style: AppTypography.mono(fontSize: 11, color: i == _step ? AppColors.neonRed : AppColors.textMuted, fontWeight: i == _step ? FontWeight.bold : FontWeight.normal)),
            if (i < labels.length - 1) const SizedBox(width: AppSpacing.xl),
          ],
        ],
      ),
    );
  }

  Widget _buildNavBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.lg),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderDim, width: 1.5))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (_errorMsg != null) Expanded(child: Text(_errorMsg!, style: AppTypography.mono(fontSize: 11, color: AppColors.neonRed))) else const Spacer(),
          Row(
            children: [
              if (_step > 0)
                TextButton(onPressed: _submitting ? null : () => setState(() => _step--), child: const Text('ATRÁS')),
              const SizedBox(width: AppSpacing.md),
              ElevatedButton(
                onPressed: _submitting
                    ? null
                    : () {
                        if (_step == 0) {
                          if (!_canContinueStep0()) {
                            setState(() => _errorMsg = 'Elige o crea un cliente para continuar');
                            return;
                          }
                          setState(() {
                            _errorMsg = null;
                            _step = 1;
                          });
                        } else if (_step == 1) {
                          final error = _validarPaso2();
                          if (error != null) {
                            setState(() => _errorMsg = error);
                            return;
                          }
                          setState(() {
                            _errorMsg = null;
                            _step = 2;
                          });
                        } else {
                          _submit();
                        }
                      },
                child: Text(_submitting ? 'CREANDO…' : (_step == 2 ? '▸ CREAR NEGOCIO' : 'SIGUIENTE ▸')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_step) {
      case 0:
        return _buildPasoCliente();
      case 1:
        return _buildPasoNegocio();
      default:
        return _buildPasoPago();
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

  Widget _field(String label, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppTypography.label()),
          const SizedBox(height: AppSpacing.xs),
          child,
        ]),
      );

  Widget _buildPasoCliente() {
    final clients = context.watch<ClientStore>().clients;
    return _section('¿DE QUÉ CLIENTE ES ESTE NEGOCIO?', Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: RadioListTile<bool>(
              value: false,
              groupValue: _nuevoCliente,
              onChanged: (v) => setState(() => _nuevoCliente = v!),
              title: Text('Cliente existente', style: AppTypography.sans(fontSize: 13)),
            ),
          ),
          Expanded(
            child: RadioListTile<bool>(
              value: true,
              groupValue: _nuevoCliente,
              onChanged: (v) => setState(() => _nuevoCliente = v!),
              title: Text('Nuevo cliente', style: AppTypography.sans(fontSize: 13)),
            ),
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        if (!_nuevoCliente)
          _field('Cliente', DropdownButtonFormField<int>(
            value: _clientId,
            items: [for (final c in clients) DropdownMenuItem(value: c.id, child: Text(c.name))],
            onChanged: (v) => setState(() => _clientId = v),
          ))
        else ...[
          _field('Nombre *', TextFormField(controller: _nuevoNombre, style: AppTypography.sans(fontSize: 13))),
          _field('Teléfono', TextFormField(controller: _nuevoTelefono, style: AppTypography.sans(fontSize: 13))),
          _field('Email', TextFormField(controller: _nuevoEmail, style: AppTypography.sans(fontSize: 13))),
        ],
      ],
    ));
  }

  Widget _buildPasoNegocio() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section('DATOS DEL NEGOCIO', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Nombre *', TextFormField(controller: _nombreNegocio, style: AppTypography.sans(fontSize: 13))),
            _field('Slug (URL) *', Row(children: [
              Expanded(child: TextFormField(controller: _slug, style: AppTypography.mono(fontSize: 13), onChanged: (_) => setState(() => _slugLocked = true))),
              const SizedBox(width: AppSpacing.sm),
              IconButton(
                tooltip: _slugLocked ? 'Volver a autogenerar desde el nombre' : 'Slug fijado al nombre',
                icon: Icon(_slugLocked ? Icons.lock : Icons.lock_open, size: 16, color: AppColors.textMuted),
                onPressed: () => setState(() {
                  _slugLocked = !_slugLocked;
                  if (!_slugLocked) _slug.text = generateSlug(_nombreNegocio.text);
                }),
              ),
            ])),
            if (_slug.text.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: AppSpacing.lg), child: Text('https://${_slug.text}.sellos.plicdreft.com', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted))),
            _field('Email del dueño (login) *', TextFormField(controller: _emailDueno, style: AppTypography.sans(fontSize: 13))),
            _field('Plan', DropdownButtonFormField<String>(
              value: _plan,
              items: const [DropdownMenuItem(value: 'basico', child: Text('Básico')), DropdownMenuItem(value: 'pro', child: Text('Pro')), DropdownMenuItem(value: 'premium', child: Text('Premium'))],
              onChanged: (v) => setState(() => _plan = v!),
            )),
            Row(children: [
              Expanded(child: _field('Precio mensual *', TextFormField(controller: _precioMensual, keyboardType: TextInputType.number, style: AppTypography.sans(fontSize: 13)))),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _field('Horas entre sellos', TextFormField(controller: _horasEntreSellos, keyboardType: TextInputType.number, style: AppTypography.sans(fontSize: 13)))),
            ]),
          ],
        )),
        _section('RECOMPENSAS', RecompensasEditor(initial: _recompensas, onChanged: (r) => _recompensas = r)),
        _section('TEMA (OPCIONAL)', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: _field('Color primario', _colorField(_colorPrimario))),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _field('Color secundario', _colorField(_colorSecundario))),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _field('Color de texto', _colorField(_colorTexto))),
            ]),
            Row(children: [
              Expanded(child: _field('Emoji/ícono', EmojiIconField(controller: _iconoSello, onChanged: () => setState(() {})))),
              const SizedBox(width: AppSpacing.lg),
              Expanded(flex: 3, child: _field('Texto de bienvenida', TextFormField(controller: _textoBienvenida, style: AppTypography.sans(fontSize: 13)))),
            ]),
          ],
        )),
        _section('DATOS LEGALES (RECOMENDADO — AVISO DE PRIVACIDAD)', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Responsable', TextFormField(controller: _legalResponsable, style: AppTypography.sans(fontSize: 13))),
            _field('Domicilio', TextFormField(controller: _legalDomicilio, style: AppTypography.sans(fontSize: 13))),
            _field('Contacto', TextFormField(controller: _legalContacto, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
      ],
    );
  }

  Widget _colorField(TextEditingController controller) {
    final color = _tryParseHex(controller.text);
    return Row(children: [
      Container(width: 28, height: 28, decoration: BoxDecoration(color: color ?? AppColors.borderDim, border: Border.all(color: AppColors.borderDim))),
      const SizedBox(width: AppSpacing.sm),
      Expanded(child: TextFormField(controller: controller, style: AppTypography.mono(fontSize: 12), onChanged: (_) => setState(() {}))),
    ]);
  }

  Color? _tryParseHex(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '');
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null || cleaned.length != 6) return null;
    return Color(0xFF000000 | value);
  }

  Widget _buildPasoPago() {
    return _section('PRIMER PAGO (OPCIONAL)', Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          value: _registrarPago,
          onChanged: (v) => setState(() {
            _registrarPago = v!;
            if (_registrarPago && _montoPago.text.isEmpty) _montoPago.text = _precioMensual.text;
          }),
          title: Text('Registrar el primer pago ahora', style: AppTypography.sans(fontSize: 13)),
          contentPadding: EdgeInsets.zero,
        ),
        if (_registrarPago) ...[
          _field('Monto', TextFormField(controller: _montoPago, keyboardType: TextInputType.number, style: AppTypography.sans(fontSize: 13))),
          _field('Método', DropdownButtonFormField<String>(
            value: _metodoPago,
            items: const [
              DropdownMenuItem(value: 'transferencia', child: Text('Transferencia')),
              DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
              DropdownMenuItem(value: 'otro', child: Text('Otro')),
            ],
            onChanged: (v) => setState(() => _metodoPago = v!),
          )),
          _field('Referencia (clave de rastreo, opcional)', TextFormField(controller: _referenciaPago, style: AppTypography.sans(fontSize: 13))),
          _field('Cubre hasta', InkWell(
            onTap: _pickCubreHasta,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(border: Border.all(color: AppColors.borderDim)),
              child: Text(_fmtDate(_cubreHasta ?? _sugerirCubreHasta()), style: AppTypography.mono(fontSize: 13)),
            ),
          )),
        ],
      ],
    ));
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget _buildResultado() {
    final negocio = _negocioCreado!;
    final dueno = _resultado!['dueno'] as Map<String, dynamic>;
    final client = negocio.client;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.xl),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
          child: Text('${negocio.nombre.toUpperCase()} — CREADO', style: AppTypography.display(fontSize: 22)),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _section('URL Y CERTIFICADO HTTPS', _buildCertificadoBlock(negocio)),
                _section('CREDENCIALES DEL DUEÑO', _buildCredencialesBlock(dueno, client)),
                _section('QR Y CARTEL', _buildQrBlock(negocio)),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.lg),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.borderDim, width: 1.5))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ElevatedButton(onPressed: () => widget.onFinish(negocio), child: const Text('▸ IR A LA FICHA DEL NEGOCIO')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCertificadoBlock(SellifyNegocio negocio) {
    switch (negocio.certificado) {
      case SellifyCertificado.listo:
        return Row(children: [
          const Icon(Icons.check_circle, size: 16, color: AppColors.neonGreen),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(negocio.url, style: AppTypography.mono(fontSize: 13, color: AppColors.textPrimary))),
          TextButton(onPressed: () => launchUrl(Uri.parse(negocio.url)), child: const Text('ABRIR')),
        ]);
      case SellifyCertificado.error:
        return Row(children: [
          const Icon(Icons.error_outline, size: 16, color: AppColors.neonRed),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text('No se pudo activar el HTTPS para este negocio.', style: AppTypography.sans(fontSize: 13, color: AppColors.neonRed))),
          TextButton(
            onPressed: () async {
              await context.read<SellifyStore>().emitirCertificado(negocio.slug);
              _iniciarPolling();
            },
            child: const Text('REINTENTAR'),
          ),
        ]);
      case SellifyCertificado.pendiente:
      case SellifyCertificado.ninguno:
        return Row(children: [
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neonAmber)),
          const SizedBox(width: AppSpacing.sm),
          Text('Activando HTTPS… ($negocio.url)'.replaceAll('\$negocio.url', negocio.url), style: AppTypography.mono(fontSize: 12, color: AppColors.neonAmber)),
        ]);
    }
  }

  Widget _buildCredencialesBlock(Map<String, dynamic> dueno, Client client) {
    final email = dueno['email'] as String;
    final password = dueno['password_temporal'] as String;
    final telefono = client.phone;
    final mensaje = 'Hola! Tu panel de Sellito ya está listo.\nEntra en https://${_negocioCreado!.slug}.sellos.plicdreft.com/panel\nUsuario: $email\nContraseña temporal: $password';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _field('Correo', Text(email, style: AppTypography.mono(fontSize: 13))),
        _field('Contraseña temporal', Text(password, style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.neonRed))),
        Row(children: [
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'Usuario: $email\nContraseña: $password'));
              _toast('Credenciales copiadas');
            },
            icon: const Icon(Icons.copy, size: 14),
            label: const Text('COPIAR'),
          ),
          const SizedBox(width: AppSpacing.md),
          ElevatedButton.icon(
            onPressed: telefono == null || telefono.isEmpty
                ? null
                : () => launchUrl(Uri.parse('https://wa.me/$telefono?text=${Uri.encodeComponent(mensaje)}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.chat, size: 14),
            label: const Text('ENVIAR POR WHATSAPP'),
          ),
        ]),
        if (telefono == null || telefono.isEmpty)
          Padding(padding: const EdgeInsets.only(top: AppSpacing.xs), child: Text('// el cliente no tiene teléfono registrado', style: AppTypography.mono(fontSize: 10, color: AppColors.textMuted))),
        const SizedBox(height: AppSpacing.md),
        Text('Esta contraseña no se volverá a mostrar.', style: AppTypography.mono(fontSize: 11, color: AppColors.neonAmber)),
      ],
    );
  }

  Widget _buildQrBlock(SellifyNegocio negocio) {
    final habilitado = negocio.certificado == SellifyCertificado.listo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<Uint8List?>(
          future: habilitado ? SellifyCartelService.generarQrPng(negocio) : Future.value(null),
          builder: (context, snapshot) {
            if (!habilitado) return Text('// disponible cuando el certificado esté listo', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted));
            if (!snapshot.hasData) return const SizedBox(width: 120, height: 120, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
            return Image.memory(snapshot.data!, width: 140, height: 140);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        ElevatedButton(
          onPressed: habilitado ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SelloCartelScreen(negocio: negocio))) : null,
          child: const Text('▸ GENERAR CARTEL'),
        ),
      ],
    );
  }
}
