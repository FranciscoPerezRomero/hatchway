import 'package:flutter/foundation.dart';
import '../api/post_api.dart';
import '../models/post.dart';

/// Mirror de ProjectStore para posts del blog.
class PostStore extends ChangeNotifier {
  final PostApi _api;
  PostStore(this._api);

  List<Post> posts = [];
  bool loading = false;
  String? error;

  Future<void> fetchPosts() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      posts = await _api.getPosts();
    } catch (_) {
      error = 'Error al cargar posts';
    }
    loading = false;
    notifyListeners();
  }

  Future<Post?> createPost(Map<String, dynamic> data) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final created = await _api.createPost(data);
      posts = [created, ...posts];
      loading = false;
      notifyListeners();
      return created;
    } catch (_) {
      error = 'Error al crear post';
      loading = false;
      notifyListeners();
      return null;
    }
  }

  Future<void> updatePost(int id, Map<String, dynamic> data) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final updated = await _api.updatePost(id, data);
      posts = [for (final p in posts) p.id == id ? updated : p];
    } catch (_) {
      error = 'Error al actualizar post';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> deletePost(int id) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _api.deletePost(id);
      posts = posts.where((p) => p.id != id).toList();
    } catch (_) {
      error = 'Error al eliminar post';
    }
    loading = false;
    notifyListeners();
  }
}
