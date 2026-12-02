import 'package:flutter/material.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:provider/provider.dart';
import '../api/post_api.dart';
import '../models/post.dart';
import '../state/post_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/slug.dart';
import '../utils/validators.dart';
import '../widgets/project_form/chip_list_field.dart';
import '../widgets/project_form/image_picker_field.dart';

/// Resalta bloques ```lenguaje con colores reales (flutter_highlight) en
/// vez del bloque monocromo que da flutter_markdown_plus por defecto —
/// mismo problema que tenía el sitio publicado, ver NotePage.tsx.
class _CodeBlockBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    md.Element? codeElement;
    for (final child in element.children ?? const []) {
      if (child is md.Element) {
        codeElement = child;
        break;
      }
    }
    final cls = codeElement?.attributes['class'] ?? '';
    final language = cls.startsWith('language-') ? cls.substring('language-'.length) : '';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(color: AppColors.bgBlack, border: Border.fromBorderSide(BorderSide(color: AppColors.borderDim))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: HighlightView(
          element.textContent,
          language: language.isEmpty ? 'plaintext' : language,
          theme: atomOneDarkTheme,
          padding: EdgeInsets.zero,
          textStyle: AppTypography.mono(fontSize: 12),
        ),
      ),
    );
  }
}

const _kCodeBlockBefore = '\n```\n';
const _kCodeBlockAfter = '\n```\n';

/// Vista de creación/edición de un post del blog — mismo patrón de pantalla
/// completa que ProjectDetailScreen, pero de una sola sección (sin tabs).
class PostDetailScreen extends StatefulWidget {
  final Post? initial;
  final VoidCallback onBack;

  const PostDetailScreen({super.key, this.initial, required this.onBack});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  bool _previewMode = false;
  bool _uploadingImage = false;

  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _slug = TextEditingController(text: widget.initial?.slug ?? '');
  late final _excerpt = TextEditingController(text: widget.initial?.excerpt ?? '');
  late final _content = TextEditingController(text: widget.initial?.content ?? '');
  late final _seoTitle = TextEditingController(text: widget.initial?.seoTitle ?? '');
  late final _seoDescription = TextEditingController(text: widget.initial?.seoDescription ?? '');

  late bool _slugLocked = (widget.initial?.slug ?? '').isNotEmpty;
  late bool _isPublished = widget.initial?.isPublished ?? false;
  DateTime? _publishedAt;
  late List<String> _tags = [...?widget.initial?.tags];

  String? _coverImageUrl;
  String? _coverFilePath;

  @override
  void initState() {
    super.initState();
    _coverImageUrl = widget.initial?.coverImageUrl;
    _publishedAt = widget.initial?.publishedAt;
    _title.addListener(_onTitleChanged);
  }

  void _onTitleChanged() {
    if (!_slugLocked) _slug.text = generateSlug(_title.text);
  }

  @override
  void dispose() {
    _title.removeListener(_onTitleChanged);
    for (final c in [_title, _slug, _excerpt, _content, _seoTitle, _seoDescription]) {
      c.dispose();
    }
    super.dispose();
  }

  static String? _emptyToNull(String v) => v.trim().isEmpty ? null : v.trim();

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final store = context.read<PostStore>();
    final api = context.read<PostApi>();

    // Publicar sin fecha elegida a mano usa "ahora" — mismo criterio que
    // marcar is_published sin pedir siempre una fecha manual.
    final publishedAt = _isPublished ? (_publishedAt ?? DateTime.now()) : _publishedAt;

    var payload = Post(
      id: widget.initial?.id,
      slug: _slug.text.trim(),
      title: _title.text.trim(),
      isPublished: _isPublished,
      publishedAt: publishedAt,
      excerpt: _emptyToNull(_excerpt.text),
      content: _emptyToNull(_content.text),
      coverImageUrl: _coverImageUrl,
      tags: _tags,
      seoTitle: _emptyToNull(_seoTitle.text),
      seoDescription: _emptyToNull(_seoDescription.text),
    ).toCreateJson();

    if (_coverFilePath != null) {
      try {
        payload['cover_image_url'] = await api.uploadCoverImage(_coverFilePath!);
      } catch (_) {
        _toast('Post guardado, pero la imagen de portada no se pudo subir.');
      }
    }

    if (widget.initial?.id == null) {
      await store.createPost(payload);
    } else {
      await store.updatePost(widget.initial!.id!, payload);
    }

    if (!mounted) return;
    setState(() => _saving = false);
    widget.onBack();
  }

  Future<void> _pickPublishedDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _publishedAt ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _publishedAt = picked);
  }

  void _insertAtCursor(String before, String after) {
    final selection = _content.selection;
    final text = _content.text;
    final start = selection.start >= 0 ? selection.start : text.length;
    final end = selection.end >= 0 ? selection.end : text.length;
    final selected = text.substring(start, end);
    final newText = text.replaceRange(start, end, '$before$selected$after');
    _content.value = TextEditingValue(text: newText, selection: TextSelection.collapsed(offset: start + before.length + selected.length));
    setState(() {});
  }

  Future<void> _handleInsertImage() async {
    final api = context.read<PostApi>();
    final path = await pickImageFile(context);
    if (path == null) return;
    setState(() => _uploadingImage = true);
    try {
      final url = await api.uploadCoverImage(path);
      _insertAtCursor('![', ']($url)');
    } catch (_) {
      _toast('No se pudo subir la imagen.');
    }
    if (mounted) setState(() => _uploadingImage = false);
  }

  void _handleInsertCodeBlock() => _insertAtCursor(_kCodeBlockBefore, _kCodeBlockAfter);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildTopBar(),
        Expanded(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xxxl),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: _mainColumn()),
                  const SizedBox(width: AppSpacing.xxl),
                  Expanded(child: _sideColumn()),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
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
                  child: Row(
                    children: [
                      const Icon(Icons.arrow_back, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: AppSpacing.xs),
                      Text('VOLVER', style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xl),
              Text(
                _title.text.trim().isEmpty ? (widget.initial == null ? 'NUEVO POST' : widget.initial!.title.toUpperCase()) : _title.text.toUpperCase(),
                style: AppTypography.display(fontSize: 24),
              ),
            ],
          ),
          Container(
            decoration: BoxDecoration(boxShadow: AppColors.hardShadow(offset: 4)),
            child: ElevatedButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'GUARDANDO…' : '▸ GUARDAR POST'),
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

  Widget _field(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTypography.label()),
          const SizedBox(height: AppSpacing.xs),
          child,
        ],
      ),
    );
  }

  Widget _mainColumn() {
    return Column(
      children: [
        _section('GENERAL', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Título *  — encabezado del post', TextFormField(controller: _title, style: AppTypography.sans(fontSize: 13), validator: (v) => requiredField(v, 'El título es requerido'), onChanged: (_) => setState(() {}))),
            _field(
              _slugLocked ? 'Slug *  — URL del post (/blog/tu-slug)' : 'Slug *  //auto — se genera del título hasta que lo edites a mano',
              TextFormField(
                controller: _slug,
                style: AppTypography.sans(fontSize: 13),
                validator: (v) => requiredField(v, 'El slug es requerido'),
                onChanged: (v) => setState(() => _slugLocked = v.isNotEmpty && v != generateSlug(_title.text)),
              ),
            ),
            _field('Extracto — resumen corto para la card del listado', TextFormField(controller: _excerpt, maxLines: 2, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
        _section('CONTENIDO (MARKDOWN)', _contentEditor()),
      ],
    );
  }

  Widget _contentEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _modeTab('EDITAR', !_previewMode, () => setState(() => _previewMode = false)),
            const SizedBox(width: AppSpacing.sm),
            _modeTab('VISTA PREVIA', _previewMode, () => setState(() => _previewMode = true)),
            if (!_previewMode) ...[
              const Spacer(),
              OutlinedButton.icon(
                onPressed: _uploadingImage ? null : _handleInsertImage,
                icon: const Icon(Icons.image_outlined, size: 14),
                label: Text(_uploadingImage ? 'SUBIENDO…' : 'IMAGEN', style: AppTypography.mono(fontSize: 11)),
              ),
              const SizedBox(width: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _handleInsertCodeBlock,
                icon: const Icon(Icons.code, size: 14),
                label: Text('CÓDIGO', style: AppTypography.mono(fontSize: 11)),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_previewMode)
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 320),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border.all(color: AppColors.borderDim, width: 1.5)),
            child: _content.text.trim().isEmpty
                ? Text('// nada que previsualizar todavía', style: AppTypography.mono(fontSize: 12, color: AppColors.textMuted))
                : MarkdownBody(
                    data: _content.text,
                    selectable: false,
                    builders: {'pre': _CodeBlockBuilder()},
                    styleSheet: MarkdownStyleSheet(
                      p: AppTypography.sans(fontSize: 13),
                      h1: AppTypography.display(fontSize: 22),
                      h2: AppTypography.display(fontSize: 18),
                      h3: AppTypography.sans(fontSize: 15, color: AppColors.textPrimary),
                      code: AppTypography.mono(fontSize: 12, color: AppColors.neonRed),
                      blockquoteDecoration: const BoxDecoration(border: Border(left: BorderSide(color: AppColors.neonRed, width: 3))),
                      a: AppTypography.sans(fontSize: 13, color: AppColors.neonRed),
                    ),
                  ),
          )
        else
          TextFormField(
            controller: _content,
            maxLines: 18,
            style: AppTypography.mono(fontSize: 13),
            decoration: const InputDecoration(hintText: '# Título\n\nEscribe en Markdown...', alignLabelWithHint: true),
          ),
      ],
    );
  }

  Widget _modeTab(String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.neonRed.withValues(alpha: 0.12) : Colors.transparent,
          border: Border.all(color: active ? AppColors.neonRed : AppColors.borderDim, width: 1.5),
        ),
        child: Text(label, style: AppTypography.mono(fontSize: 11, fontWeight: FontWeight.w700, color: active ? AppColors.neonRed : AppColors.textSecondary)),
      ),
    );
  }

  Widget _sideColumn() {
    return Column(
      children: [
        _section('PORTADA', ImagePickerField(
          labelText: 'Imagen de portada — usada en la card y encabezado del post',
          localFilePath: _coverFilePath,
          existingUrl: _coverImageUrl,
          onFilePicked: (path) => setState(() => _coverFilePath = path),
          onCleared: () => setState(() {
            _coverFilePath = null;
            _coverImageUrl = null;
          }),
        )),
        _section('PUBLICACIÓN', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() => _isPublished = !_isPublished),
              child: Row(
                children: [
                  Checkbox(value: _isPublished, onChanged: (v) => setState(() => _isPublished = v ?? false), activeColor: AppColors.neonRed),
                  Expanded(child: Text('Publicado — visible en el blog público', style: AppTypography.sans(fontSize: 12, color: AppColors.textPrimary))),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _field(
              'Fecha de publicación — vacío usa la fecha en que actives "Publicado"',
              InkWell(
                onTap: _pickPublishedDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: AppColors.surfaceBlockAlt, border: Border.all(color: AppColors.borderDim, width: 1.5)),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        _publishedAt == null ? 'Sin elegir' : '${_publishedAt!.year}-${_publishedAt!.month.toString().padLeft(2, '0')}-${_publishedAt!.day.toString().padLeft(2, '0')}',
                        style: AppTypography.sans(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        )),
        _section('TAGS', ChipListField(items: _tags, hintText: 'Tag — Enter para agregar', onChanged: (v) => setState(() => _tags = v))),
        _section('SEO (opcional)', Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field('Título SEO — vacío usa el título', TextFormField(controller: _seoTitle, style: AppTypography.sans(fontSize: 13))),
            _field('Descripción SEO — vacío usa el extracto', TextFormField(controller: _seoDescription, maxLines: 2, style: AppTypography.sans(fontSize: 13))),
          ],
        )),
      ],
    );
  }
}
