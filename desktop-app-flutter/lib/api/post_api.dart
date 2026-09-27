import 'package:dio/dio.dart';
import '../models/post.dart';

class PostApi {
  final Dio _dio;
  PostApi(this._dio);

  // La barra final importa — ver nota en project_api.dart.
  Future<List<Post>> getPosts() async {
    final res = await _dio.get('/api/posts/');
    return (res.data as List).map((e) => Post.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Post> createPost(Map<String, dynamic> data) async {
    final res = await _dio.post('/api/posts/', data: data);
    return Post.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Post> updatePost(int id, Map<String, dynamic> data) async {
    final res = await _dio.put('/api/posts/$id', data: data);
    return Post.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deletePost(int id) async {
    await _dio.delete('/api/posts/$id');
  }

  /// Imagen de portada — mismo endpoint genérico que usan las screenshots
  /// de proyectos, subida ANTES de crear/actualizar el post.
  Future<String> uploadCoverImage(String filePath) async {
    final form = FormData.fromMap({'file': await MultipartFile.fromFile(filePath)});
    final res = await _dio.post('/api/upload', data: form);
    return res.data['url'] as String;
  }
}
