import 'package:da1/src/core/errors/failure.dart';
import 'package:da1/src/features/user/home/data/datasources/daily_meal_remote_data_source.dart';
import 'package:dartz/dartz.dart';

abstract class DailyMealRepository {
  Future<Either<Failure, Map<String, dynamic>>> addDailyMeal({
    required String mealId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  });

  Future<Either<Failure, Map<String, dynamic>>> addDailyIngredient({
    required String ingredientId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  });

  Future<Either<Failure, Map<String, dynamic>>> updateDailyMeal({
    required String dailyMealId,
    required double quantityKg,
    bool isIngredient = false,
  });

  Future<Either<Failure, Map<String, dynamic>>> deleteDailyMeal({
    required String dailyMealId,
    bool isIngredient = false,
  });
}

class DailyMealRepositoryImpl implements DailyMealRepository {
  final DailyMealRemoteDataSource remoteDataSource;

  DailyMealRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, Map<String, dynamic>>> addDailyMeal({
    required String mealId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  }) async {
    try {
      final result = await remoteDataSource.addDailyMeal(
        mealId: mealId,
        mealType: mealType,
        quantityKg: quantityKg,
        loggedAt: loggedAt,
      );
      return Right(result);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> addDailyIngredient({
    required String ingredientId,
    required String mealType,
    required double quantityKg,
    required String loggedAt,
  }) async {
    try {
      final result = await remoteDataSource.addDailyIngredient(
        ingredientId: ingredientId,
        mealType: mealType,
        quantityKg: quantityKg,
        loggedAt: loggedAt,
      );
      return Right(result);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> updateDailyMeal({
    required String dailyMealId,
    required double quantityKg,
    bool isIngredient = false,
  }) async {
    try {
      final result = await remoteDataSource.updateDailyMeal(
        dailyMealId: dailyMealId,
        quantityKg: quantityKg,
        isIngredient: isIngredient,
      );
      return Right(result);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> deleteDailyMeal({
    required String dailyMealId,
    bool isIngredient = false,
  }) async {
    try {
      final result = await remoteDataSource.deleteDailyMeal(
        dailyMealId: dailyMealId,
        isIngredient: isIngredient,
      );
      return Right(result);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
