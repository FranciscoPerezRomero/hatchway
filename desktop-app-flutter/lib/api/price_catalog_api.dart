import 'package:dio/dio.dart';
import '../models/price_catalog_item.dart';

class PriceCatalogApi {
  final Dio _dio;
  PriceCatalogApi(this._dio);

  // La barra final importa — ver nota en project_api.dart.
  Future<List<PriceCatalogItem>> getItems() async {
    final res = await _dio.get('/api/price-catalog/');
    return (res.data as List).map((e) => PriceCatalogItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<PriceCatalogItem> createItem(Map<String, dynamic> data) async {
    final res = await _dio.post('/api/price-catalog/', data: data);
    return PriceCatalogItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<PriceCatalogItem> updateItem(int id, Map<String, dynamic> data) async {
    final res = await _dio.put('/api/price-catalog/$id', data: data);
    return PriceCatalogItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteItem(int id) async {
    await _dio.delete('/api/price-catalog/$id');
  }
}
