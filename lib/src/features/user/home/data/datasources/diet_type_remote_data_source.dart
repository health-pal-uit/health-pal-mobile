import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

abstract class DietTypeRemoteDataSource {
  Future<List<dynamic>> getDietTypes();
}

class DietTypeRemoteDataSourceImpl implements DietTypeRemoteDataSource {
  final Dio dio;

  DietTypeRemoteDataSourceImpl({required this.dio});

  @override
  Future<List<dynamic>> getDietTypes() async {
    try {
      final response = await dio.get('/diet-types');

      if (response.statusCode == 200) {
        return response.data['data']['data'] as List<dynamic>;
      } else {
        throw Exception('Failed to fetch diet types');
      }
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint(
          'GET /diet-types failed (HTTP ${e.response?.statusCode ?? 'unavailable'}, ${e.type.name})',
        );
      }
      throw Exception('Failed to fetch diet types: $e');
    } catch (e) {
      throw Exception('Failed to fetch diet types: $e');
    }
  }
}
