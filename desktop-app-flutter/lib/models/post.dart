class Post {
  int? id;
  DateTime? createdAt;
  DateTime? updatedAt;

  String slug;
  String title;
  bool isPublished;
  DateTime? publishedAt;

  String? excerpt;
  String? content;
  String? coverImageUrl;
  List<String> tags;

  String? seoTitle;
  String? seoDescription;

  Post({
    this.id,
    this.createdAt,
    this.updatedAt,
    this.slug = '',
    this.title = '',
    this.isPublished = false,
    this.publishedAt,
    this.excerpt,
    this.content,
    this.coverImageUrl,
    List<String>? tags,
    this.seoTitle,
    this.seoDescription,
  }) : tags = tags ?? [];

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        id: j['id'] as int?,
        createdAt: j['created_at'] != null ? DateTime.tryParse(j['created_at'] as String) : null,
        updatedAt: j['updated_at'] != null ? DateTime.tryParse(j['updated_at'] as String) : null,
        slug: j['slug'] as String? ?? '',
        title: j['title'] as String? ?? '',
        isPublished: j['is_published'] as bool? ?? false,
        publishedAt: j['published_at'] != null ? DateTime.tryParse(j['published_at'] as String) : null,
        excerpt: j['excerpt'] as String?,
        content: j['content'] as String?,
        coverImageUrl: j['cover_image_url'] as String?,
        tags: (j['tags'] as List? ?? []).cast<String>(),
        seoTitle: j['seo_title'] as String?,
        seoDescription: j['seo_description'] as String?,
      );

  /// Payload para POST/PUT — excluye id/created_at/updated_at.
  Map<String, dynamic> toCreateJson() => {
        'slug': slug,
        'title': title,
        'is_published': isPublished,
        'published_at': publishedAt?.toIso8601String(),
        'excerpt': excerpt,
        'content': content,
        'cover_image_url': coverImageUrl,
        'tags': tags,
        'seo_title': seoTitle,
        'seo_description': seoDescription,
      };
}
