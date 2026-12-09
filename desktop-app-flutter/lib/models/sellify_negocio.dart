import 'client.dart';

/// Modelos del contrato de la API de admin de Sellify (v1.2), usados por el
/// módulo "Sellos" de Hatchway. Hatchway nunca escribe en la base de Sellify:
/// estos objetos solo reflejan lo que la API de admin devuelve, fusionada
/// con lo que Hatchway guarda localmente (`client`, `precio_mensual`,
/// `notas`) — ver app/routers/sellify.py `_merge`.
class Recompensa {
  final int sellos;
  final String premio;

  const Recompensa({required this.sellos, required this.premio});

  factory Recompensa.fromJson(Map<String, dynamic> json) => Recompensa(
        sellos: json['sellos'] as int,
        premio: json['premio'] as String,
      );

  Map<String, dynamic> toJson() => {'sellos': sellos, 'premio': premio};
}

class SellifyTema {
  final String? colorPrimario;
  final String? colorSecundario;
  final String? colorTexto;
  final String? iconoSello;
  final String? textoBienvenida;
  final String estilo;
  final List<String> coloresLogo;

  const SellifyTema({
    this.colorPrimario,
    this.colorSecundario,
    this.colorTexto,
    this.iconoSello,
    this.textoBienvenida,
    this.estilo = 'clasico',
    this.coloresLogo = const [],
  });

  factory SellifyTema.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SellifyTema();
    return SellifyTema(
      colorPrimario: json['color_primario'] as String?,
      colorSecundario: json['color_secundario'] as String?,
      colorTexto: json['color_texto'] as String?,
      iconoSello: json['icono_sello'] as String?,
      textoBienvenida: json['texto_bienvenida'] as String?,
      estilo: json['estilo'] as String? ?? 'clasico',
      coloresLogo: (json['colores_logo'] as List<dynamic>?)?.map((c) => c as String).toList() ?? const [],
    );
  }

  Map<String, dynamic> toJson() => {
        if (colorPrimario != null) 'color_primario': colorPrimario,
        if (colorSecundario != null) 'color_secundario': colorSecundario,
        if (colorTexto != null) 'color_texto': colorTexto,
        if (iconoSello != null) 'icono_sello': iconoSello,
        if (textoBienvenida != null) 'texto_bienvenida': textoBienvenida,
      };
}

class SellifyDatosLegales {
  final String? responsable;
  final String? domicilio;
  final String? contacto;

  const SellifyDatosLegales({this.responsable, this.domicilio, this.contacto});

  factory SellifyDatosLegales.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SellifyDatosLegales();
    return SellifyDatosLegales(
      responsable: json['responsable'] as String?,
      domicilio: json['domicilio'] as String?,
      contacto: json['contacto'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (responsable != null) 'responsable': responsable,
        if (domicilio != null) 'domicilio': domicilio,
        if (contacto != null) 'contacto': contacto,
      };
}

/// Qué funciones de Pro tiene habilitadas el negocio según su plan (contrato
/// v1.4). Si Sellify no manda este mapa (negocio viejo, respuesta parcial),
/// se asume todo apagado — más seguro que asumir todo prendido.
class SellifyFunciones {
  final bool selloPersonalizado;
  final bool metricasDia;
  final bool premiosIntermedios;
  final bool dobleSello;

  const SellifyFunciones({
    this.selloPersonalizado = false,
    this.metricasDia = false,
    this.premiosIntermedios = false,
    this.dobleSello = false,
  });

  factory SellifyFunciones.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SellifyFunciones();
    return SellifyFunciones(
      selloPersonalizado: json['sello_personalizado'] as bool? ?? false,
      metricasDia: json['metricas_dia'] as bool? ?? false,
      premiosIntermedios: json['premios_intermedios'] as bool? ?? false,
      dobleSello: json['doble_sello'] as bool? ?? false,
    );
  }
}

class SellifyMetricas {
  final int clientes;
  final int sellos30d;
  final int canjes30d;

  const SellifyMetricas({this.clientes = 0, this.sellos30d = 0, this.canjes30d = 0});

  factory SellifyMetricas.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SellifyMetricas();
    return SellifyMetricas(
      clientes: json['clientes'] as int? ?? 0,
      sellos30d: json['sellos_30d'] as int? ?? 0,
      canjes30d: json['canjes_30d'] as int? ?? 0,
    );
  }
}

/// Estado calculado por Sellify (zona America/Mexico_City). Ver
/// FASE_C.md sección 0 / contrato Fase B para las reglas exactas.
enum SellifyEstado { alDia, porVencer, vencido, inactivo, demo }

SellifyEstado _estadoFromString(String s) => switch (s) {
      'al_dia' => SellifyEstado.alDia,
      'por_vencer' => SellifyEstado.porVencer,
      'vencido' => SellifyEstado.vencido,
      'inactivo' => SellifyEstado.inactivo,
      'demo' => SellifyEstado.demo,
      _ => SellifyEstado.vencido,
    };

extension SellifyEstadoLabel on SellifyEstado {
  String get label => switch (this) {
        SellifyEstado.alDia => 'AL DÍA',
        SellifyEstado.porVencer => 'POR VENCER',
        SellifyEstado.vencido => 'VENCIDO',
        SellifyEstado.inactivo => 'INACTIVO',
        SellifyEstado.demo => 'DEMO',
      };
}

enum SellifyCertificado { ninguno, pendiente, listo, error }

SellifyCertificado _certificadoFromString(String s) => switch (s) {
      'ninguno' => SellifyCertificado.ninguno,
      'pendiente' => SellifyCertificado.pendiente,
      'listo' => SellifyCertificado.listo,
      'error' => SellifyCertificado.error,
      _ => SellifyCertificado.ninguno,
    };

/// Una cuenta de acceso al panel del negocio (contrato v1.5) — dueño o
/// cajero. Viene de `GET /negocios/{slug}/usuarios`, que Sellify entrega
/// solo cuando despliega esa versión; antes de eso da 404.
class SellifyUsuario {
  final String email;
  final String rol;
  final bool activo;
  final bool debeCambiarPassword;
  final DateTime createdAt;

  const SellifyUsuario({
    required this.email,
    required this.rol,
    required this.activo,
    required this.debeCambiarPassword,
    required this.createdAt,
  });

  factory SellifyUsuario.fromJson(Map<String, dynamic> json) => SellifyUsuario(
        email: json['email'] as String,
        rol: json['rol'] as String,
        activo: json['activo'] as bool,
        debeCambiarPassword: json['debe_cambiar_password'] as bool,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class SellifyPago {
  final int id;
  final double amount;
  final String status;
  final DateTime? date;
  final DateTime? cubreHasta;
  final String? metodo;
  final String? referencia;
  final bool sincronizado;
  final DateTime createdAt;

  const SellifyPago({
    required this.id,
    required this.amount,
    required this.status,
    required this.date,
    required this.cubreHasta,
    required this.metodo,
    required this.referencia,
    required this.sincronizado,
    required this.createdAt,
  });

  factory SellifyPago.fromJson(Map<String, dynamic> json) => SellifyPago(
        id: json['id'] as int,
        amount: (json['amount'] as num).toDouble(),
        status: json['status'] as String,
        date: json['date'] != null ? DateTime.parse(json['date'] as String) : null,
        cubreHasta: json['cubre_hasta'] != null ? DateTime.parse(json['cubre_hasta'] as String) : null,
        metodo: json['metodo'] as String?,
        referencia: json['referencia'] as String?,
        sincronizado: json['sincronizado'] as bool,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

class SellifyNegocio {
  final int id;
  final String slug;
  final String nombre;
  final String url;
  final String plan;
  final bool activo;
  final DateTime? pagadoHasta;
  final SellifyEstado estado;
  final int horasEntreSellos;
  final List<Recompensa> recompensas;
  final SellifyTema tema;
  final SellifyDatosLegales datosLegales;
  final SellifyCertificado certificado;
  final bool esDemo;
  final DateTime createdAt;
  final SellifyMetricas metricas;
  final Client client;
  final double precioMensual;
  final String? notas;
  final List<SellifyPago> pagos;
  final String? logo;
  final String? sello;
  final SellifyFunciones funciones;
  final List<int> dobleSelloDias;
  final String? emailDueno;

  const SellifyNegocio({
    required this.id,
    required this.slug,
    required this.nombre,
    required this.url,
    required this.plan,
    required this.activo,
    required this.pagadoHasta,
    required this.estado,
    required this.horasEntreSellos,
    required this.recompensas,
    required this.tema,
    required this.datosLegales,
    required this.certificado,
    required this.esDemo,
    required this.createdAt,
    required this.metricas,
    required this.client,
    required this.precioMensual,
    this.notas,
    this.pagos = const [],
    this.logo,
    this.sello,
    this.funciones = const SellifyFunciones(),
    this.dobleSelloDias = const [],
    this.emailDueno,
  });

  /// La última recompensa es siempre la meta (`sellos`/`premio` del
  /// contrato v1.1 son solo un espejo de este elemento).
  Recompensa get meta => recompensas.last;
  int get metaSellos => meta.sellos;
  String get premio => meta.premio;

  /// Recompensas antes de la meta, en orden ascendente de sellos.
  List<Recompensa> get recompensasIntermedias => recompensas.length > 1 ? recompensas.sublist(0, recompensas.length - 1) : const [];

  factory SellifyNegocio.fromJson(Map<String, dynamic> json) {
    final rawRecompensas = json['recompensas'] as List<dynamic>?;
    final recompensas = rawRecompensas != null && rawRecompensas.isNotEmpty
        ? rawRecompensas.map((r) => Recompensa.fromJson(r as Map<String, dynamic>)).toList()
        : [Recompensa(sellos: json['meta_sellos'] as int, premio: json['premio'] as String)];
    recompensas.sort((a, b) => a.sellos.compareTo(b.sellos));

    return SellifyNegocio(
      id: json['id'] as int,
      slug: json['slug'] as String,
      nombre: json['nombre'] as String,
      url: json['url'] as String,
      plan: json['plan'] as String,
      activo: json['activo'] as bool,
      pagadoHasta: json['pagado_hasta'] != null ? DateTime.parse(json['pagado_hasta'] as String) : null,
      estado: _estadoFromString(json['estado'] as String),
      horasEntreSellos: json['horas_entre_sellos'] as int? ?? 4,
      recompensas: recompensas,
      tema: SellifyTema.fromJson(json['tema'] as Map<String, dynamic>?),
      datosLegales: SellifyDatosLegales.fromJson(json['datos_legales'] as Map<String, dynamic>?),
      certificado: _certificadoFromString(json['certificado'] as String),
      esDemo: json['es_demo'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      metricas: SellifyMetricas.fromJson(json['metricas'] as Map<String, dynamic>?),
      client: Client.fromJson(json['client'] as Map<String, dynamic>),
      precioMensual: (json['precio_mensual'] as num).toDouble(),
      notas: json['notas'] as String?,
      pagos: json['pagos'] != null ? (json['pagos'] as List<dynamic>).map((p) => SellifyPago.fromJson(p as Map<String, dynamic>)).toList() : const [],
      logo: json['logo'] as String?,
      sello: json['sello'] as String?,
      funciones: SellifyFunciones.fromJson(json['funciones'] as Map<String, dynamic>?),
      dobleSelloDias: (json['doble_sello_dias'] as List<dynamic>?)?.map((d) => d as int).toList() ?? const [],
      emailDueno: json['email_dueno'] as String?,
    );
  }
}
