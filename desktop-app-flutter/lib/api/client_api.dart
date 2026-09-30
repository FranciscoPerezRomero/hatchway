import 'package:dio/dio.dart';
import '../models/client.dart';

class ClientApi {
  final Dio _dio;
  ClientApi(this._dio);

  // La barra final importa — ver nota en project_api.dart.
  Future<List<Client>> getClients({String? search}) async {
    final res = await _dio.get('/api/clients/', queryParameters: search != null && search.isNotEmpty ? {'search': search} : null);
    return (res.data as List).map((e) => Client.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Client> createClient(Map<String, dynamic> data) async {
    final res = await _dio.post('/api/clients/', data: data);
    return Client.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Client> updateClient(int id, Map<String, dynamic> data) async {
    final res = await _dio.put('/api/clients/$id', data: data);
    return Client.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteClient(int id) async {
    await _dio.delete('/api/clients/$id');
  }
}
