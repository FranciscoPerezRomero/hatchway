import 'package:flutter/material.dart';
import '../models/client.dart';
import '../models/post.dart';
import '../models/project.dart';
import '../models/quote.dart';
import '../screens/blog_screen.dart';
import '../screens/client_detail_screen.dart';
import '../screens/clients_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/post_detail_screen.dart';
import '../screens/project_detail_screen.dart';
import '../screens/quote_detail_screen.dart';
import '../screens/quotes_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/sello_detail_screen.dart';
import '../screens/sello_wizard_screen.dart';
import '../screens/sellos_screen.dart';
import 'sidebar_nav.dart';

enum AppSection { proyectos, blog, cotizaciones, clientes, sellos, reportes }

/// Shell persistente: el sidebar nunca se desmonta al navegar — solo el
/// panel derecho cambia entre secciones (Proyectos/Blog/Cotizaciones) y,
/// dentro de cada una, entre su galería y su vista de detalle.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppSection _section = AppSection.proyectos;

  bool _showingProjectDetail = false;
  Project? _detailProject;

  bool _showingPostDetail = false;
  Post? _detailPost;

  bool _showingQuoteDetail = false;
  Quote? _detailQuote;

  bool _showingClientDetail = false;
  Client? _detailClient;

  bool _showingSelloWizard = false;
  String? _detailSelloSlug;

  void _changeSection(AppSection section) {
    setState(() => _section = section);
  }

  void _openProjectDetail(Project? project) {
    setState(() {
      _detailProject = project;
      _showingProjectDetail = true;
    });
  }

  void _closeProjectDetail() {
    setState(() {
      _showingProjectDetail = false;
      _detailProject = null;
    });
  }

  void _openPostDetail(Post? post) {
    setState(() {
      _detailPost = post;
      _showingPostDetail = true;
    });
  }

  void _closePostDetail() {
    setState(() {
      _showingPostDetail = false;
      _detailPost = null;
    });
  }

  void _openQuoteDetail(Quote? quote) {
    setState(() {
      _detailQuote = quote;
      _showingQuoteDetail = true;
    });
  }

  void _closeQuoteDetail() {
    setState(() {
      _showingQuoteDetail = false;
      _detailQuote = null;
    });
  }

  void _openClientDetail(Client? client) {
    setState(() {
      _detailClient = client;
      _showingClientDetail = true;
    });
  }

  void _closeClientDetail() {
    setState(() {
      _showingClientDetail = false;
      _detailClient = null;
    });
  }

  void _abrirNuevoNegocio() {
    setState(() => _showingSelloWizard = true);
  }

  void _cerrarWizardSello() {
    setState(() => _showingSelloWizard = false);
  }

  void _abrirSelloDetail(String slug) {
    setState(() {
      _showingSelloWizard = false;
      _detailSelloSlug = slug;
    });
  }

  void _cerrarSelloDetail() {
    setState(() => _detailSelloSlug = null);
  }

  /// Desde la pestaña Cliente de un proyecto — salta a la sección Clientes
  /// con la ficha de ese cliente ya abierta.
  void _jumpToClient(Client client) {
    setState(() {
      _section = AppSection.clientes;
      _detailClient = client;
      _showingClientDetail = true;
    });
  }

  /// Al convertir una cotización, saltamos directo a Proyectos con el
  /// proyecto recién creado abierto.
  void _onQuoteConverted(Project project) {
    setState(() {
      _section = AppSection.proyectos;
      _showingQuoteDetail = false;
      _detailQuote = null;
      _detailProject = project;
      _showingProjectDetail = true;
    });
  }

  Widget _buildContent() {
    switch (_section) {
      case AppSection.proyectos:
        return _showingProjectDetail
            ? ProjectDetailScreen(initial: _detailProject, onBack: _closeProjectDetail, onOpenClient: _jumpToClient)
            : DashboardScreen(onOpenProject: _openProjectDetail);
      case AppSection.blog:
        return _showingPostDetail
            ? PostDetailScreen(initial: _detailPost, onBack: _closePostDetail)
            : BlogScreen(onOpenPost: _openPostDetail);
      case AppSection.cotizaciones:
        return _showingQuoteDetail
            ? QuoteDetailScreen(initial: _detailQuote, onBack: _closeQuoteDetail, onConverted: _onQuoteConverted)
            : QuotesScreen(onOpenQuote: _openQuoteDetail);
      case AppSection.clientes:
        return _showingClientDetail
            ? ClientDetailScreen(initial: _detailClient, onBack: _closeClientDetail, onOpenProject: _openProjectDetailFromClient, onOpenSello: _jumpToSello)
            : ClientsScreen(onOpenClient: _openClientDetail);
      case AppSection.sellos:
        if (_detailSelloSlug != null) {
          return SelloDetailScreen(slug: _detailSelloSlug!, onBack: _cerrarSelloDetail);
        }
        if (_showingSelloWizard) {
          return SelloWizardScreen(onBack: _cerrarWizardSello, onFinish: (negocio) => _abrirSelloDetail(negocio.slug));
        }
        return SellosScreen(onOpenNegocio: (n) => _abrirSelloDetail(n!.slug), onNuevoNegocio: _abrirNuevoNegocio);
      case AppSection.reportes:
        return const ReportsScreen();
    }
  }

  /// Desde la sección "Sellos" en la ficha de un cliente — salta a la
  /// sección Sellos con la ficha de ese negocio ya abierta.
  void _jumpToSello(String slug) {
    setState(() {
      _section = AppSection.sellos;
      _showingSelloWizard = false;
      _detailSelloSlug = slug;
    });
  }

  /// Desde "Proyectos vinculados" en la ficha de un cliente — salta a la
  /// sección Proyectos con ese proyecto ya abierto.
  void _openProjectDetailFromClient(Project project) {
    setState(() {
      _section = AppSection.proyectos;
      _detailProject = project;
      _showingProjectDetail = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          SidebarNav(currentSection: _section, onSectionChanged: _changeSection),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }
}
