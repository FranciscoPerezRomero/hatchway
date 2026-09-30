import 'package:dio/dio.dart';
import '../models/payment.dart';

class PaymentApi {
  final Dio _dio;
  PaymentApi(this._dio);

  // La barra final importa — ver nota en project_api.dart.
  Future<List<Payment>> getPayments({int? clientId, int? projectId}) async {
    final query = <String, dynamic>{};
    if (clientId != null) query['client_id'] = clientId;
    if (projectId != null) query['project_id'] = projectId;
    final res = await _dio.get('/api/payments/', queryParameters: query.isEmpty ? null : query);
    return (res.data as List).map((e) => Payment.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Payment> createPayment(Map<String, dynamic> data) async {
    final res = await _dio.post('/api/payments/', data: data);
    return Payment.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Payment> updatePayment(int id, Map<String, dynamic> data) async {
    final res = await _dio.put('/api/payments/$id', data: data);
    return Payment.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deletePayment(int id) async {
    await _dio.delete('/api/payments/$id');
  }
}
