import 'package:dio/dio.dart';
import '../models/project.dart';
import '../models/quote.dart';

class QuoteApi {
  final Dio _dio;
  QuoteApi(this._dio);

  // La barra final importa — ver nota en project_api.dart.
  Future<List<Quote>> getQuotes() async {
    final res = await _dio.get('/api/quotes/');
    return (res.data as List).map((e) => Quote.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Quote> createQuote(Map<String, dynamic> data) async {
    final res = await _dio.post('/api/quotes/', data: data);
    return Quote.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Quote> updateQuote(int id, Map<String, dynamic> data) async {
    final res = await _dio.put('/api/quotes/$id', data: data);
    return Quote.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteQuote(int id) async {
    await _dio.delete('/api/quotes/$id');
  }

  /// Convierte una cotización aceptada en un Project real del portafolio.
  Future<(Quote, Project)> convertQuote(int id) async {
    final res = await _dio.post('/api/quotes/$id/convert');
    final data = res.data as Map<String, dynamic>;
    return (Quote.fromJson(data['quote'] as Map<String, dynamic>), Project.fromJson(data['project'] as Map<String, dynamic>));
  }
}
