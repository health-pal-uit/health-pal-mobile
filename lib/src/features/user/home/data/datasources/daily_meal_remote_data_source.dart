import 'package:dio/dio.dart';

abstract class DailyMealRemoteDataSource {
  Future<Map<String, dynamic>> addDailyMeal({
    required String mealId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  });

  Future<Map<String, dynamic>> addDailyIngredient({
    required String ingredientId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  });

  Future<Map<String, dynamic>> updateDailyMeal({
    required String dailyMealId,
    required double quantityKg,
    bool isIngredient = false,
  });

  Future<Map<String, dynamic>> deleteDailyMeal({
    required String dailyMealId,
    bool isIngredient = false,
  });
}

class DailyMealRemoteDataSourceImpl implements DailyMealRemoteDataSource {
  final Dio dio;

  DailyMealRemoteDataSourceImpl({required this.dio});

  @override
  Future<Map<String, dynamic>> addDailyMeal({
    required String mealId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  }) => _addDiaryEntry(
    '/daily-meals',
    {'meal_id': mealId},
    mealType: mealType,
    quantityKg: quantityKg,
    loggedAt: loggedAt,
  );

  @override
  Future<Map<String, dynamic>> addDailyIngredient({
    required String ingredientId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  }) => _addDiaryEntry(
    '/daily-ingres',
    {'ingredient_id': ingredientId},
    mealType: mealType,
    quantityKg: quantityKg,
    loggedAt: loggedAt,
  );

  Future<Map<String, dynamic>> _addDiaryEntry(
    String endpoint,
    Map<String, String> foodId, {
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  }) async {
    try {
      final requestData = {
        ...foodId,
        'meal_type': mealType,
        'quantity_kg': quantityKg,
        'logged_at': loggedAt,
      };

      final response = await dio.post(endpoint, data: requestData);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data['data'] as Map<String, dynamic>;
      }
      throw Exception(
        'Failed to save diary entry - Status: ${response.statusCode}',
      );
    } catch (e) {
      if (e is DioException) {
        throw Exception('Network error: ${e.message}');
      }
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> updateDailyMeal({
    required String dailyMealId,
    required double quantityKg,
    bool isIngredient = false,
  }) async {
    try {
      final requestData = {'quantity_kg': quantityKg};

      final endpoint = isIngredient ? '/daily-ingres' : '/daily-meals';
      final response = await dio.patch(
        '$endpoint/$dailyMealId',
        data: requestData,
      );

      if (response.statusCode == 200) {
        return response.data['data'] as Map<String, dynamic>;
      }
      throw Exception(
        'Failed to update diary entry - Status: ${response.statusCode}',
      );
    } catch (e) {
      if (e is DioException) {
        throw Exception('Network error: ${e.message}');
      }
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> deleteDailyMeal({
    required String dailyMealId,
    bool isIngredient = false,
  }) async {
    try {
      final endpoint = isIngredient ? '/daily-ingres' : '/daily-meals';
      final response = await dio.delete('$endpoint/$dailyMealId');

      if (response.statusCode == 200) {
        return response.data['data'] as Map<String, dynamic>;
      }
      throw Exception(
        'Failed to delete diary entry - Status: ${response.statusCode}',
      );
    } catch (e) {
      if (e is DioException) {
        throw Exception('Network error: ${e.message}');
      }
      rethrow;
    }
  }
}
