import 'package:da1/src/core/errors/failure.dart';
import 'package:da1/src/features/user/home/data/datasources/meal_remote_data_source.dart';
import 'package:da1/src/features/user/home/data/models/food_recognition_result.dart';
import 'package:dartz/dartz.dart';

abstract class MealRepository {
  Future<Either<Failure, List<dynamic>>> searchMeals(String name);
  Future<Either<Failure, List<dynamic>>> searchIngredients(String name);
  Future<Either<Failure, Map<String, dynamic>>> getIngredientById(
    String ingredientId,
  );
  Future<Either<Failure, List<dynamic>>> getFavoriteMeals({
    int page = 1,
    int limit = 10,
  });
  Future<Either<Failure, bool>> checkIfFavorited(String mealId);
  Future<Either<Failure, void>> addFavorite(String userId, String mealId);
  Future<Either<Failure, void>> removeFavorite(String favId);
  Future<Either<Failure, Map<String, dynamic>>> getMealById(String mealId);
  Future<Either<Failure, List<dynamic>>> getUserContributions();
  Future<Either<Failure, Map<String, dynamic>>> createMealContribution(
    Map<String, dynamic> data,
    String? imagePath,
  );
  Future<Either<Failure, void>> deleteContributedMeal(String contributionId);
  Future<Either<Failure, FoodRecognitionResult>> analyzeMealImage(
    String imagePath,
  );
}

extension FoodCatalogueSearch on MealRepository {
  Future<Either<Failure, List<Map<String, dynamic>>>> searchFoods(
    String name,
  ) async {
    final [meals, ingredients] = await Future.wait([
      searchMeals(name),
      searchIngredients(name),
    ]);
    final results = <Map<String, dynamic>>[];
    Failure? failure;
    for (final (response, isMeal) in [(meals, true), (ingredients, false)]) {
      response.fold(
        (error) => failure ??= error,
        (rows) => results.addAll(
          rows.whereType<Map<String, dynamic>>().map(
            (row) => {...row, '_isMeal': isMeal},
          ),
        ),
      );
    }
    final searchFailure = failure;
    if (results.isEmpty && searchFailure != null) return Left(searchFailure);
    return Right(results);
  }
}

class MealRepositoryImpl implements MealRepository {
  final MealRemoteDataSource remoteDataSource;

  MealRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, List<dynamic>>> searchMeals(String name) async {
    try {
      final meals = await remoteDataSource.searchMeals(name);
      return Right(meals);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<dynamic>>> searchIngredients(String name) async {
    try {
      final ingredients = await remoteDataSource.searchIngredients(name);
      return Right(ingredients);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> getIngredientById(
    String ingredientId,
  ) async {
    try {
      final ingredient = await remoteDataSource.getIngredientById(ingredientId);
      return Right(ingredient);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<dynamic>>> getFavoriteMeals({
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final meals = await remoteDataSource.getFavoriteMeals(
        page: page,
        limit: limit,
      );
      return Right(meals);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, bool>> checkIfFavorited(String mealId) async {
    try {
      final isFavorited = await remoteDataSource.checkIfFavorited(mealId);
      return Right(isFavorited);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addFavorite(
    String userId,
    String mealId,
  ) async {
    try {
      await remoteDataSource.addFavorite(userId, mealId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> removeFavorite(String favId) async {
    try {
      await remoteDataSource.removeFavorite(favId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> getMealById(
    String mealId,
  ) async {
    try {
      final meal = await remoteDataSource.getMealById(mealId);
      return Right(meal);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<dynamic>>> getUserContributions() async {
    try {
      final contributions = await remoteDataSource.getUserContributions();
      return Right(contributions);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> createMealContribution(
    Map<String, dynamic> data,
    String? imagePath,
  ) async {
    try {
      final result = await remoteDataSource.createMealContribution(
        data,
        imagePath,
      );
      return Right(result);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteContributedMeal(
    String contributionId,
  ) async {
    try {
      await remoteDataSource.deleteContributedMeal(contributionId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, FoodRecognitionResult>> analyzeMealImage(
    String imagePath,
  ) async {
    try {
      final result = await remoteDataSource.analyzeMealImage(imagePath);
      return Right(result);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
