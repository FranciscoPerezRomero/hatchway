import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/sellify_negocio.dart';
import '../state/sellify_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/sellify/emoji_icon_field.dart';
import '../widgets/sellify/recompensas_editor.dart';
import '../widgets/sellify/swatch_colors.dart';
import 'sello_cartel_screen.dart';

/// Ficha de un negocio de Sellos (Sellito) — 4 pestañas: Resumen,
/// Configuración, Pagos, Accesos. Ver FASE_C.md sección 4.
class SelloDetailScreen extends StatefulWidget {
  final String slug;
  final VoidCallback onBack;

  const SelloDetailScreen({super.key, required this.slug, required this.onBack});

  @override
  State<SelloDetailScreen> createState() => _SelloDetailScreenState();
}

class _SelloDetailScreenState extends State<SelloDetailScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _loading = true;
  bool _savingConfig = false;
  bool _subiendoLogo = false;
  bool _subiendoSello = false;

  late TextEditingController _nombre;
  late TextEditingController _horasEntreSellos;
  late TextEditingController _precioMensual;
  late TextEditingController _notas;
  late TextEditingController _colorPrimario;
  late TextEditingController _colorSecundario;
  late TextEditingController _colorTexto;
  late TextEditingController _iconoSello;
  late TextEditingController _textoBienvenida;
  late TextEditingController _legalResponsable;
  late TextEditingController _legalDomicilio;
  late TextEditingController _legalContacto;
  late String _plan;
  late String _planOriginal;
  late List<Recompensa> _recompensas;
  bool _recompensasChanged = false;
  late Set<int> _dobleSelloDias;
  late String _estilo;

  /// `null` = cargando, `[]` = sin usuarios o Sellify todavía no tiene
  /// desplegado el contrato v1.5 (da 404 hasta entonces).
  List<SellifyUsuario>? _usuarios;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _initControllers(null);
    _cargarUsuarios();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final negocio = await context.read<SellifyStore>().refreshNegocio(widget.slug);
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (negocio != null) _initControllers(negocio);
      });
    });
  }

  void _initControllers(SellifyNegocio? n) {
    _nombre = TextEditingController(text: n?.nombre ?? '');
    _horasEntreSellos = TextEditingController(text: (n?.horasEntreSellos ?? 4).toString());
    _precioMensual = TextEditingController(text: n?.precioMensual.toStringAsFixed(2) ?? '');
    _notas = TextEditingController(text: n?.notas ?? '');
    _colorPrimario = TextEditingController(text: n?.tema.colorPrimario ?? '#1A1A1A');
    _colorSecundario = TextEditingController(text: n?.tema.colorSecundario ?? '#FFFFFF');
    _colorTexto = TextEditingController(text: n?.tema.colorTexto ?? '#1A1A1A');
    _iconoSello = TextEditingController(text: n?.tema.iconoSello ?? '');
    _textoBienvenida = TextEditingController(text: n?.tema.textoBienvenida ?? '');
    _legalResponsable = TextEditingController(text: n?.datosLegales.responsable ?? '');
    _legalDomicilio = TextEditingController(text: n?.datosLegales.domicilio ?? '');
    _legalContacto = TextEditingController(text: n?.datosLegales.contacto ?? '');
    _plan = n?.plan ?? 'basico';
    _planOriginal = _plan;
    _recompensas = n?.recompensas ?? const [Recompensa(sellos: 10, premio: '')];
    _dobleSelloDias = {...(n?.dobleSelloDias ?? const [])};
    _estilo = n?.tema.estilo ?? 'clasico';
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (final c in [_nombre, _horasEntreSellos, _precioMensual, _notas, _colorPrimario, _colorSecundario, _colorTexto, _iconoSello, _textoBienvenida, _legalResponsable, _legalDomicilio, _legalContacto]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Map<String, dynamic>? _nonEmpty(Map<String, dynamic> m) => m.values.every((v) => v == null) ? null : m;

  Future<void> _guardarConfiguracion(SellifyNegocio negocio) async {
    if (_recompensasChanged) {
      final ok = await confirmActionDialog(
        context,
        title: 'CAMBIAR RECOMPENSAS',
        message: 'Los clientes conservan sus sellos. Si bajas la meta, quienes ya la alcanzaron podrán canjear de inmediato.',
        confirmLabel: 'GUARDAR',
      );
      if (!ok) return;
    }
    setState(() => _savingConfig = true);
    final body = <String, dynamic>{
      'precio_mensual': double.tryParse(_precioMensual.text) ?? negocio.precioMensual,
      'notas': _notas.text.trim().isEmpty ? null : _notas.text.trim(),
      'nombre': _nombre.text.trim(),
      'plan': _plan,
      'horas_entre_sellos': int.tryParse(_horasEntreSellos.text) ?? negocio.horasEntreSellos,
      'recompensas': [for (final r in _recompensas) r.toJson()],
      'doble_sello_dias': _dobleSelloDias.toList()..sort(),
      'tema': _nonEmpty({
        'estilo': _estilo,
        'color_primario': _colorPrimario.text.trim().isEmpty ? null : _colorPrimario.text.trim(),
        'color_secundario': _colorSecundario.text.trim().isEmpty ? null : _colorSecundario.text.trim(),
        'color_texto': _colorTexto.text.trim().isEmpty ? null : _colorTexto.text.trim(),
        'icono_sello': _iconoSello.text.trim().isEmpty ? null : _iconoSello.text.trim(),
        'texto_bienvenida': _textoBienvenida.text.trim().isEmpty ? null : _textoBienvenida.text.trim(),
      }),
      'datos_legales': _nonEmpty({
        'responsable': _legalResponsable.text.trim().isEmpty ? null : _legalResponsable.text.trim(),
        'domicilio': _legalDomicilio.text.trim().isEmpty ? null : _legalDomicilio.text.trim(),
        'contacto': _legalContacto.text.trim().isEmpty ? null : _legalContacto.text.trim(),
      }),
    };
    if (!mounted) return;
    try {
      await context.read<SellifyStore>().actualizarNegocio(negocio.slug, body);
      if (!mounted) return;
      setState(() {
        _savingConfig = false;
        _recompensasChanged = false;
      });
      _toast('Negocio actualizado');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingConfig = false);
      _toast(_describeConfigError(e));
    }
  }

  /// A diferencia de `_describeLogoError`, aquí sí puede llegar un
  /// `requiere_plan` (ver personalización.md v1.4 sección 2.1) si se
  /// intentó guardar algo de Pro con un negocio Básico.
  String _describeConfigError(Object e) {
    if (e is DioException) {
      final detail = (e.response?.data is Map) ? (e.response!.data as Map)['detail'] : null;
      if (detail is Map && detail['codigo'] == 'requiere_plan') {
        final planMinimo = detail['plan_minimo'] as String? ?? 'pro';
        return 'Esta opción es del paquete ${planMinimo[0].toUpperCase()}${planMinimo.substring(1)}';
      }
    }
    return 'No se pudo guardar — revisa los datos e intenta de nuevo';
  }

  Future<void> _subirLogo(SellifyNegocio negocio) async {
    final result = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'], allowMultiple: false);
    if (result == null || result.files.isEmpty || !mounted) return;
    final path = result.files.single.path;
    if (path == null || !mounted) return;
    setState(() => _subiendoLogo = true);
    try {
      await context.read<SellifyStore>().subirLogo(negocio.slug, path);
      if (!mounted) return;
      _toast('Logo actualizado');
    } catch (e) {
      if (!mounted) return;
      _toast(_describeLogoError(e));
    } finally {
      if (mounted) setState(() => _subiendoLogo = false);
    }
  }

  Future<void> _quitarLogo(SellifyNegocio negocio) async {
    final ok = await confirmActionDialog(
      context,
      title: 'QUITAR LOGO',
      message: '¿Quitar el logo de "${negocio.nombre}"? La tarjeta y el ícono de la app volverán al estado sin logo.',
      confirmLabel: 'QUITAR',
    );
    if (!ok || !mounted) return;
    setState(() => _subiendoLogo = true);
    try {
      await context.read<SellifyStore>().quitarLogo(negocio.slug);
      if (!mounted) return;
      _toast('Logo eliminado');
    } catch (_) {
      if (!mounted) return;
      _toast('No se pudo quitar el logo');
    } finally {
      if (mounted) setState(() => _subiendoLogo = false);
    }
  }

  /// Hatchway reenvía los errores de Sellify como `{"detail": {"codigo":
  /// "...", ...}}` (ver personalización.md sección 1.1).
  String _describeLogoError(Object e) {
    String? codigo;
    if (e is DioException) {
      final detail = (e.response?.data is Map) ? (e.response!.data as Map)['detail'] : null;
      if (detail is Map) codigo = detail['codigo'] as String?;
    }
    return switch (codigo) {
      'logo_formato_no_soportado' => 'Usa una imagen PNG, JPG o WebP',
      'logo_invalido' => 'El archivo no es una imagen válida',
      'logo_muy_chico' => 'La imagen es muy chica (mínimo 64 px)',
      'logo_muy_grande' => 'La imagen pesa más de 2 MB',
      _ => 'No se pudo subir el logo. Intenta de nuevo.',
    };
  }

  Future<void> _subirSello(SellifyNegocio negocio) async {
    final result = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['png', 'webp'], allowMultiple: false);
    if (result == null || result.files.isEmpty || !mounted) return;
    final path = result.files.single.path;
    if (path == null || !mounted) return;
    setState(() => _subiendoSello = true);
    try {
      await context.read<SellifyStore>().subirSello(negocio.slug, path);
      if (!mounted) return;
      _toast('Sello actualizado');
    } catch (e) {
      if (!mounted) return;
      _toast(_describeSelloError(e));
    } finally {
      if (mounted) setState(() => _subiendoSello = false);
    }
  }

  Future<void> _quitarSello(SellifyNegocio negocio) async {
    final ok = await confirmActionDialog(
      context,
      title: 'QUITAR SELLO',
      message: '¿Quitar la imagen del sello de "${negocio.nombre}"? La tarjeta volverá a usar el emoji (o la ★ si no hay ninguno).',
      confirmLabel: 'QUITAR',
    );
    if (!ok || !mounted) return;
    setState(() => _subiendoSello = true);
    try {
      await context.read<SellifyStore>().quitarSello(negocio.slug);
      if (!mounted) return;
      _toast('Sello eliminado');
    } catch (_) {
      if (!mounted) return;
      _toast('No se pudo quitar el sello');
    } finally {
      if (mounted) setState(() => _subiendoSello = false);
    }
  }

  String _describeSelloError(Object e) {
    String? codigo;
    if (e is DioException) {
      final detail = (e.response?.data is Map) ? (e.response!.data as Map)['detail'] : null;
      if (detail is Map) codigo = detail['codigo'] as String?;
    }
    return switch (codigo) {
      'sello_formato_no_soportado' => 'Usa una imagen PNG o WebP',
      'sello_invalido' => 'El archivo no es una imagen válida',
      'sello_muy_chico' => 'La imagen es muy chica (mínimo 64 px)',
      'sello_muy_grande' => 'La imagen pesa más de 1 MB',
      'requiere_plan' => 'El sello personalizado es del paquete Pro',
      _ => 'No se pudo subir el sello. Intenta de nuevo.',
    };
  }

  Future<void> _toggleActivo(SellifyNegocio negocio) async {
    final activar = !negocio.activo;
    final ok = await confirmActionDialog(
      context,
      title: activar ? 'ACTIVAR NEGOCIO' : 'DESACTIVAR NEGOCIO',
      message: activar ? '¿Reactivar "${negocio.nombre}"? Sus clientes podrán volver a juntar sellos.' : '¿Desactivar "${negocio.nombre}"? El panel del cajero dejará de dar sellos.',
      confirmLabel: activar ? 'ACTIVAR' : 'DESACTIVAR',
    );
    if (!ok || !mounted) return;
    final store = context.read<SellifyStore>();
    try {
      if (activar) {
        await store.activarNegocio(negocio.slug);
      } else {
        await store.desactivarNegocio(negocio.slug);
      }
    } catch (_) {
      _toast('No se pudo cambiar el estado del negocio');
    }
  }

  @override
  Widget build(BuildContext context) {
    final negocio = context.watch<SellifyStore>().bySlug(widget.slug);
    if (_loading || negocio == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        _buildTopBar(negocio),
        _buildTabBar(),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _scrollPad(_buildResumenTab(negocio)),
              _scrollPad(_buildConfiguracionTab(negocio)),
              _scrollPad(_buildPagosTab(negocio)),
              _scrollPad(_buildAccesosTab(negocio)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _scrollPad(Widget child) => SingleChildScrollView(padding: const EdgeInsets.all(AppSpacing.xxxl), child: child);

  Widget _buildTopBar(SellifyNegocio negocio) {
    final (borderColor, fg) = AppColors.sellifyEstadoColors(negocio.estado.label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl, vertical: AppSpacing.xl),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(negocio.nombre.toUpperCase(), style: AppTypography.display(fontSize: 24)),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(border: Border.all(color: borderColor, width: 1)),
                  child: Text(negocio.estado.label, style: AppTypography.mono(fontSize: 10, color: fg)),
                ),
              ],
            ),
          ]),
          Row(children: [
            OutlinedButton(onPressed: () => _toggleActivo(negocio), child: Text(negocio.activo ? 'DESACTIVAR' : 'ACTIVAR')),
            const SizedBox(width: AppSpacing.md),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SelloCartelScreen(negocio: negocio))),
              child: const Text('▸ CARTEL'),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDim, width: 1.5))),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: const [Tab(text: 'RESUMEN'), Tab(text: 'CONFIGURACIÓN'), Tab(text: 'PAGOS'), Tab(text: 'ACCESOS')],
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

  Widget _bloqueadoCard(String mensaje) => Row(
        children: [
          const Icon(Icons.lock_outline, size: 16, color: AppColors.textMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(mensaje, style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted))),
        ],
      );

  Widget _field(String label, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppTypography.label()),
          const SizedBox(height: AppSpacing.xs),
          child,
        ]),
      );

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

  String _fmtDate(DateTime? d) => d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget _buildResumenTab(SellifyNegocio negocio) {
    return Column(
      children: [
        Row(children: [
          Expanded(child: _metricCard('VENCE', _fmtDate(negocio.pagadoHasta), AppColors.neonAmber)),
          const SizedBox(width: AppSpacing.lg),
          Expanded(child: _metricCard('CLIENTES', '${negocio.metricas.clientes}', AppColors.neonCyan)),
          const SizedBox(width: AppSpacing.lg),
          Expanded(child: _metricCard('SELLOS/30D', '${negocio.metricas.sellos30d}', AppColors.neonGreen)),
          const SizedBox(width: AppSpacing.lg),
          Expanded(child: _metricCard('CANJES/30D', '${negocio.metricas.canjes30d}', AppColors.neonMagenta)),
        ]),
        const SizedBox(height: AppSpacing.xl),
        _section('RECOMPENSAS', Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [for (final r in negocio.recompensas) _recompensaBadge(r, esMeta: r == negocio.recompensas.last)],
        )),
        _section('URL', Row(children: [
          Expanded(child: Text(negocio.url, style: AppTypography.mono(fontSize: 13))),
          TextButton(onPressed: () => launchUrl(Uri.parse(negocio.url)), child: const Text('ABRIR')),
        ])),
      ],
    );
  }

  Widget _recompensaBadge(Recompensa r, {required bool esMeta}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(border: Border.all(color: esMeta ? AppColors.neonRed : AppColors.borderDim, width: esMeta ? 1.5 : 1)),
      child: Text('${r.sellos} sellos → ${r.premio}', style: AppTypography.mono(fontSize: 12, color: esMeta ? AppColors.neonRed : AppColors.textSecondary)),
    );
  }

  Widget _colorField(TextEditingController controller) {
    final cleaned = controller.text.trim().replaceFirst('#', '');
    final value = cleaned.length == 6 ? int.tryParse(cleaned, radix: 16) : null;
    final color = value != null ? Color(0xFF000000 | value) : null;
    return Row(children: [
      Container(width: 28, height: 28, decoration: BoxDecoration(color: color ?? AppColors.borderDim, border: Border.all(color: AppColors.borderDim))),
      const SizedBox(width: AppSpacing.sm),
      Expanded(child: TextFormField(controller: controller, style: AppTypography.mono(fontSize: 12), onChanged: (_) => setState(() {}))),
    ]);
  }

  Widget _buildLogoSection(SellifyNegocio negocio) {
    return _section('LOGO', Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 96,
          height: 96,
          alignment: Alignment.center,
          decoration: BoxDecoration(border: Border.all(color: AppColors.borderDim), color: AppColors.surfaceBlockAlt),
          child: negocio.logo != null
              ? Image.network(
                  negocio.logo!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
                )
              : const Icon(Icons.image_outlined, color: AppColors.textMuted, size: 28),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PNG con fondo transparente, cuadrado, mínimo 512 px. Máximo 2 MB.', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
              const SizedBox(height: AppSpacing.sm),
              Row(children: [
                ElevatedButton(
                  onPressed: _subiendoLogo ? null : () => _subirLogo(negocio),
                  child: Text(_subiendoLogo ? 'SUBIENDO…' : (negocio.logo != null ? 'REEMPLAZAR' : 'SUBIR LOGO')),
                ),
                if (negocio.logo != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(onPressed: _subiendoLogo ? null : () => _quitarLogo(negocio), child: const Text('QUITAR')),
                ],
              ]),
            ],
          ),
        ),
      ],
    ));
  }

  /// El emoji es de todos los planes (contrato v1.8); solo la imagen del sello
  /// es de Pro (`funciones.sello_personalizado`).
  Widget _buildSelloSection(SellifyNegocio negocio) {
    final imagenPermitida = negocio.funciones.selloPersonalizado;
    // En Básico Sellito no aplica una imagen guardada: la vista previa usa el emoji.
    final mostrarImagen = imagenPermitida && negocio.sello != null;
    return _section('SELLO PERSONALIZADO', Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.borderDim), color: AppColors.surfaceBlockAlt),
          child: mostrarImagen
              ? ClipOval(
                  child: Image.network(
                    negocio.sello!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
                  ),
                )
              : Text(_iconoSello.text.trim().isNotEmpty ? _iconoSello.text.trim() : '★', style: AppTypography.display(fontSize: 22)),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _field('Emoji/ícono', EmojiIconField(controller: _iconoSello, onChanged: () => setState(() {}))),
              if (!imagenPermitida)
                _bloqueadoCard('Imagen propia como sello: disponible en Pro. En Básico se usa el emoji (★ si no eliges uno).')
              else ...[
              Text('Si subes una imagen (PNG o WebP, máximo 1 MB), tiene prioridad sobre el emoji.', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
              const SizedBox(height: AppSpacing.sm),
              Row(children: [
                ElevatedButton(
                  onPressed: _subiendoSello ? null : () => _subirSello(negocio),
                  child: Text(_subiendoSello ? 'SUBIENDO…' : (negocio.sello != null ? 'REEMPLAZAR IMAGEN' : 'SUBIR IMAGEN')),
                ),
                if (negocio.sello != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(onPressed: _subiendoSello ? null : () => _quitarSello(negocio), child: const Text('QUITAR IMAGEN')),
                ],
              ]),
              ],
            ],
          ),
        ),
      ],
    ));
  }

  static const _diasSemana = [(1, 'LUN'), (2, 'MAR'), (3, 'MIÉ'), (4, 'JUE'), (5, 'VIE'), (6, 'SÁB'), (7, 'DOM')];

  static const _estilos = [
    ('clasico', 'Clásico'),
    ('limpio', 'Limpio'),
    ('retro', 'Retro'),
    ('papel_picado', 'Papel picado'),
    ('perforado', 'Perforado'),
    ('neon', 'Neón'),
  ];

  Widget _buildEstiloSelector() {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final (valor, etiqueta) in _estilos)
          InkWell(
            onTap: () => setState(() => _estilo = valor),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _estilo == valor ? AppColors.neonRed.withValues(alpha: 0.15) : Colors.transparent,
                border: Border.all(color: _estilo == valor ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
              ),
              child: Text(etiqueta, style: AppTypography.mono(fontSize: 12, color: _estilo == valor ? AppColors.neonRed : AppColors.textSecondary)),
            ),
          ),
      ],
    );
  }

  Widget _buildSwatchesSecundario(SellifyNegocio negocio) {
    final primario = _colorPrimario.text.trim();
    final sugerencias = <String, String>{
      if (negocio.tema.coloresLogo.isNotEmpty) for (final (i, c) in negocio.tema.coloresLogo.indexed) 'Logo ${i + 1}': c,
      'Cartulina clara': mixHex(primario, kCartulinaClaraBase, 0.28),
      'Cartulina oscura': mixHex(primario, kCartulinaOscuraBase, 0.62),
      'Kraft': kKraft,
      'Crema': kCrema,
    };
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final entry in sugerencias.entries)
            Tooltip(
              message: '${entry.key} (${entry.value})',
              child: InkWell(
                onTap: () => setState(() => _colorSecundario.text = entry.value),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: parseHex(entry.value) ?? AppColors.borderDim, border: Border.all(color: AppColors.borderDim)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDobleSelloSection(SellifyNegocio negocio) {
    if (!negocio.funciones.dobleSello) {
      return _section('DOBLE SELLO', _bloqueadoCard('Disponible en Pro — elige días (p. ej. los martes) en que cada visita da 2 sellos.'));
    }
    return _section('DOBLE SELLO', Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Los días marcados, cada sello que se dé cuenta doble.', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final (valor, etiqueta) in _diasSemana)
              InkWell(
                onTap: () => setState(() => _dobleSelloDias.contains(valor) ? _dobleSelloDias.remove(valor) : _dobleSelloDias.add(valor)),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _dobleSelloDias.contains(valor) ? AppColors.neonRed.withValues(alpha: 0.15) : Colors.transparent,
                    border: Border.all(color: _dobleSelloDias.contains(valor) ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
                  ),
                  child: Text(etiqueta, style: AppTypography.mono(fontSize: 12, color: _dobleSelloDias.contains(valor) ? AppColors.neonRed : AppColors.textSecondary)),
                ),
              ),
          ],
        ),
      ],
    ));
  }

  Widget _buildConfiguracionTab(SellifyNegocio negocio) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLogoSection(negocio),
        _buildSelloSection(negocio),
        _section('DATOS DEL NEGOCIO', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Nombre', TextFormField(controller: _nombre, style: AppTypography.sans(fontSize: 13))),
            _field('Plan', DropdownButtonFormField<String>(
              value: _plan,
              items: const [DropdownMenuItem(value: 'basico', child: Text('Básico')), DropdownMenuItem(value: 'pro', child: Text('Pro'))],
              onChanged: (v) => setState(() => _plan = v!),
            )),
            if (_plan == 'basico' && _planOriginal != 'basico')
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                child: Text('La configuración de Pro se conserva pero deja de verse.', style: AppTypography.mono(fontSize: 11, color: AppColors.neonAmber)),
              ),
            Row(children: [
              Expanded(child: _field('Precio mensual', TextFormField(controller: _precioMensual, keyboardType: TextInputType.number, style: AppTypography.sans(fontSize: 13)))),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _field('Horas entre sellos', TextFormField(controller: _horasEntreSellos, keyboardType: TextInputType.number, style: AppTypography.sans(fontSize: 13)))),
            ]),
            _field('Notas (internas)', TextFormField(controller: _notas, maxLines: 3, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
        _section('RECOMPENSAS', RecompensasEditor(
          initial: _recompensas,
          bloqueadoAgregar: !negocio.funciones.premiosIntermedios,
          onChanged: (r) {
            _recompensas = r;
            _recompensasChanged = true;
          },
        )),
        _buildDobleSelloSection(negocio),
        _section('TEMA', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ESTILO DE TARJETA', style: AppTypography.sectionTitle()),
                TextButton.icon(
                  onPressed: () => launchUrl(Uri.parse(negocio.url)),
                  icon: const Icon(Icons.open_in_new, size: 14),
                  label: const Text('VER TARJETA'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _buildEstiloSelector(),
            const SizedBox(height: AppSpacing.lg),
            Row(children: [
              Expanded(child: _field('Color primario', _colorField(_colorPrimario))),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _field('Color secundario', _colorField(_colorSecundario))),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: _field('Color de texto', _colorField(_colorTexto))),
            ]),
            _buildSwatchesSecundario(negocio),
            _field('Texto de bienvenida', TextFormField(controller: _textoBienvenida, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
        _section('DATOS LEGALES', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Responsable', TextFormField(controller: _legalResponsable, style: AppTypography.sans(fontSize: 13))),
            _field('Domicilio', TextFormField(controller: _legalDomicilio, style: AppTypography.sans(fontSize: 13))),
            _field('Contacto', TextFormField(controller: _legalContacto, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton(
            onPressed: _savingConfig ? null : () => _guardarConfiguracion(negocio),
            child: Text(_savingConfig ? 'GUARDANDO…' : '▸ GUARDAR CAMBIOS'),
          ),
        ),
      ],
    );
  }

  Widget _buildPagosTab(SellifyNegocio negocio) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: () => _abrirRegistrarPago(negocio),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('REGISTRAR PAGO'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (negocio.pagos.isEmpty) Text('// sin_pagos_registrados()', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted)),
        for (final pago in negocio.pagos) _pagoRow(negocio, pago),
      ],
    );
  }

  Widget _pagoRow(SellifyNegocio negocio, SellifyPago pago) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border.all(color: AppColors.borderDim, width: 1)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('\$${pago.amount.toStringAsFixed(0)} — ${pago.metodo ?? 'sin método'}', style: AppTypography.sans(fontSize: 13, fontWeight: FontWeight.w600)),
              Text('${_fmtDate(pago.date)} · cubre hasta ${_fmtDate(pago.cubreHasta)}${pago.referencia != null ? ' · ${pago.referencia}' : ''}', style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted)),
            ],
          ),
          if (!pago.sincronizado)
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(border: Border.all(color: AppColors.neonAmber, width: 1)),
                child: Text('NO SINCRONIZADO', style: AppTypography.mono(fontSize: 10, color: AppColors.neonAmber)),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton(
                onPressed: () async {
                  try {
                    await context.read<SellifyStore>().sincronizarPago(pago.id, negocio.slug);
                    _toast('Pago sincronizado con Sellify');
                  } catch (_) {
                    _toast('Sellify sigue sin responder — intenta más tarde');
                  }
                },
                child: const Text('REINTENTAR'),
              ),
            ])
          else
            const Icon(Icons.check_circle, size: 16, color: AppColors.neonGreen),
        ],
      ),
    );
  }

  Future<void> _abrirRegistrarPago(SellifyNegocio negocio) async {
    final monto = TextEditingController(text: negocio.precioMensual.toStringAsFixed(2));
    final referencia = TextEditingController();
    String metodo = 'transferencia';
    DateTime cubreHasta = _sugerirCubreHasta(negocio.pagadoHasta);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialogState) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceBlock,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.borderDim, width: 1.5)),
          title: Text('REGISTRAR PAGO', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _field('Monto', TextFormField(controller: monto, keyboardType: TextInputType.number, style: AppTypography.sans(fontSize: 13))),
                _field('Método', DropdownButtonFormField<String>(
                  value: metodo,
                  items: const [
                    DropdownMenuItem(value: 'transferencia', child: Text('Transferencia')),
                    DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
                    DropdownMenuItem(value: 'otro', child: Text('Otro')),
                  ],
                  onChanged: (v) => setDialogState(() => metodo = v!),
                )),
                _field('Referencia (opcional)', TextFormField(controller: referencia, style: AppTypography.sans(fontSize: 13))),
                _field('Cubre hasta', InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(context: dialogContext, initialDate: cubreHasta, firstDate: DateTime.now(), lastDate: DateTime(2100));
                    if (picked != null) setDialogState(() => cubreHasta = picked);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    decoration: BoxDecoration(border: Border.all(color: AppColors.borderDim)),
                    child: Text(_fmtDate(cubreHasta), style: AppTypography.mono(fontSize: 13)),
                  ),
                )),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('CANCELAR')),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                try {
                  final resultado = await context.read<SellifyStore>().registrarPago(negocio.slug, {
                    'amount': double.tryParse(monto.text) ?? negocio.precioMensual,
                    'date': DateTime.now().toIso8601String().split('T').first,
                    'cubre_hasta': cubreHasta.toIso8601String().split('T').first,
                    'metodo': metodo,
                    if (referencia.text.trim().isNotEmpty) 'referencia': referencia.text.trim(),
                  });
                  if (resultado['sincronizado'] == false) {
                    _toast(resultado['aviso'] as String? ?? 'Pago guardado, pero no sincronizado con Sellify');
                  } else {
                    _toast('Pago registrado');
                  }
                } catch (_) {
                  _toast('No se pudo registrar el pago');
                }
              },
              child: const Text('GUARDAR'),
            ),
          ],
        );
      }),
    );
  }

  DateTime _sugerirCubreHasta(DateTime? pagadoHasta) {
    final hoy = DateTime.now();
    final base = pagadoHasta != null && pagadoHasta.isAfter(hoy) ? pagadoHasta : hoy;
    final mes = base.month == 12 ? 1 : base.month + 1;
    final anio = base.month == 12 ? base.year + 1 : base.year;
    final ultimoDia = DateTime(anio, mes + 1, 0).day;
    return DateTime(anio, mes, base.day > ultimoDia ? ultimoDia : base.day);
  }

  Future<void> _cargarUsuarios() async {
    try {
      final usuarios = await context.read<SellifyStore>().listarUsuarios(widget.slug);
      if (!mounted) return;
      setState(() => _usuarios = usuarios);
    } catch (_) {
      if (!mounted) return;
      setState(() => _usuarios = const []);
    }
  }

  Widget _buildAccesosTab(SellifyNegocio negocio) {
    final crearEmail = TextEditingController();
    final emailDueno = TextEditingController(text: negocio.emailDueno ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section('CUENTA DEL DUEÑO', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              negocio.emailDueno != null
                  ? 'Correo con el que se registró el dueño — nota rápida de contacto.'
                  : 'Este negocio no tiene guardado el correo del dueño (se creó antes de este cambio). Agrégalo aquí.',
              style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(children: [
              Expanded(child: TextFormField(controller: emailDueno, style: AppTypography.sans(fontSize: 13), decoration: const InputDecoration(hintText: 'correo@ejemplo.com'))),
              const SizedBox(width: AppSpacing.md),
              OutlinedButton(
                onPressed: () async {
                  final valor = emailDueno.text.trim();
                  if (valor.isEmpty || valor == negocio.emailDueno) return;
                  try {
                    await context.read<SellifyStore>().actualizarNegocio(negocio.slug, {'email_dueno': valor});
                    _toast('Correo del dueño guardado');
                  } catch (_) {
                    _toast('No se pudo guardar el correo');
                  }
                },
                child: const Text('GUARDAR'),
              ),
            ]),
          ],
        )),
        _section('CREAR CAJERO', Row(children: [
          Expanded(child: TextFormField(controller: crearEmail, style: AppTypography.sans(fontSize: 13), decoration: const InputDecoration(hintText: 'correo@ejemplo.com'))),
          const SizedBox(width: AppSpacing.md),
          ElevatedButton(
            onPressed: () async {
              if (crearEmail.text.trim().isEmpty) return;
              try {
                final res = await context.read<SellifyStore>().crearUsuario(negocio.slug, email: crearEmail.text.trim());
                _mostrarCredenciales(res);
                crearEmail.clear();
                _cargarUsuarios();
              } catch (_) {
                _toast('No se pudo crear el usuario (¿correo ya registrado?)');
              }
            },
            child: const Text('CREAR'),
          ),
        ])),
        _section('USUARIOS', _buildUsuariosList(negocio)),
      ],
    );
  }

  Widget _buildUsuariosList(SellifyNegocio negocio) {
    final usuarios = _usuarios;
    if (usuarios == null) {
      return const Padding(padding: EdgeInsets.all(AppSpacing.md), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
    }
    if (usuarios.isEmpty) {
      return Text(
        'No hay nada que mostrar todavía — esta lista llega con el próximo despliegue de Sellito (contrato v1.5), o este negocio aún no tiene usuarios.',
        style: AppTypography.mono(fontSize: 11, color: AppColors.textMuted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final u in usuarios) _usuarioRow(negocio, u)],
    );
  }

  Widget _usuarioRow(SellifyNegocio negocio, SellifyUsuario u) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border.all(color: AppColors.borderDim, width: 1.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u.email, style: AppTypography.sans(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Row(children: [
                      Text(u.rol.toUpperCase(), style: AppTypography.mono(fontSize: 10, color: AppColors.textSecondary, letterSpacing: 1)),
                      const SizedBox(width: AppSpacing.sm),
                      Text(u.activo ? 'ACTIVO' : 'INACTIVO', style: AppTypography.mono(fontSize: 10, color: u.activo ? AppColors.neonGreen : AppColors.neonRed)),
                      if (u.debeCambiarPassword) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Text('CONTRASEÑA TEMPORAL PENDIENTE', style: AppTypography.mono(fontSize: 10, color: AppColors.neonAmber)),
                      ],
                    ]),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(children: [
            OutlinedButton(onPressed: () => _cambiarPasswordUsuario(negocio, u), child: const Text('CONTRASEÑA')),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton(
              onPressed: () => u.activo ? _desactivarUsuario(negocio, u) : _activarUsuario(negocio, u),
              child: Text(u.activo ? 'DESACTIVAR' : 'ACTIVAR'),
            ),
          ]),
        ],
      ),
    );
  }

  Future<void> _cambiarPasswordUsuario(SellifyNegocio negocio, SellifyUsuario u) async {
    final passwordCtrl = TextEditingController();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceBlock,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.neonRed, width: 1.5)),
        title: Text('CAMBIAR CONTRASEÑA', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('¿Cambiar la contraseña de ${u.email} (${u.rol})?', style: AppTypography.sans(fontSize: 13)),
            const SizedBox(height: AppSpacing.md),
            TextFormField(controller: passwordCtrl, style: AppTypography.sans(fontSize: 13), decoration: const InputDecoration(hintText: 'Déjalo vacío para generar una temporal')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('CANCELAR')),
          ElevatedButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('CONFIRMAR')),
        ],
      ),
    );
    if (confirmado != true) return;
    final password = passwordCtrl.text.trim();
    if (password.isNotEmpty && password.length < 8) {
      _toast('La contraseña debe tener al menos 8 caracteres');
      return;
    }
    if (!mounted) return;
    try {
      final res = await context.read<SellifyStore>().resetearPassword(negocio.slug, u.email, password: password.isEmpty ? null : password);
      if (res['password_temporal'] != null) _mostrarCredenciales(res);
      _toast('Se cerró su sesión en todos sus dispositivos.');
      _cargarUsuarios();
    } catch (_) {
      _toast('No se pudo cambiar la contraseña');
    }
  }

  Future<void> _desactivarUsuario(SellifyNegocio negocio, SellifyUsuario u) async {
    final ok = await confirmActionDialog(context, title: 'DESACTIVAR USUARIO', message: '¿Desactivar a ${u.email} (${u.rol})? No podrá entrar hasta que lo actives de nuevo.', confirmLabel: 'DESACTIVAR');
    if (!ok) return;
    if (!mounted) return;
    try {
      await context.read<SellifyStore>().desactivarUsuario(negocio.slug, u.email);
      _toast('Se cerró su sesión en todos sus dispositivos.');
      _cargarUsuarios();
    } on DioException catch (e) {
      final detail = (e.response?.data is Map) ? (e.response!.data as Map)['detail'] : null;
      if (detail is Map && detail['codigo'] == 'ultimo_dueno') {
        _toast('No se puede desactivar al único dueño activo');
      } else {
        _toast('No se pudo desactivar');
      }
    } catch (_) {
      _toast('No se pudo desactivar');
    }
  }

  Future<void> _activarUsuario(SellifyNegocio negocio, SellifyUsuario u) async {
    final ok = await confirmActionDialog(context, title: 'ACTIVAR USUARIO', message: '¿Activar a ${u.email} (${u.rol})?', confirmLabel: 'ACTIVAR');
    if (!ok) return;
    if (!mounted) return;
    try {
      await context.read<SellifyStore>().activarUsuario(negocio.slug, u.email);
      _cargarUsuarios();
    } catch (_) {
      _toast('No se pudo activar');
    }
  }

  void _mostrarCredenciales(Map<String, dynamic> res) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceBlock,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.neonRed, width: 1.5)),
        title: Text('CONTRASEÑA TEMPORAL', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${res['email']}', style: AppTypography.mono(fontSize: 13)),
            const SizedBox(height: AppSpacing.sm),
            Text('${res['password_temporal']}', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.neonRed)),
            const SizedBox(height: AppSpacing.md),
            Text('Esta contraseña no se volverá a mostrar.', style: AppTypography.mono(fontSize: 11, color: AppColors.neonAmber)),
          ],
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'Usuario: ${res['email']}\nContraseña: ${res['password_temporal']}'));
              _toast('Credenciales copiadas');
            },
            icon: const Icon(Icons.copy, size: 14),
            label: const Text('COPIAR'),
          ),
          ElevatedButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('LISTO')),
        ],
      ),
    );
  }
}
