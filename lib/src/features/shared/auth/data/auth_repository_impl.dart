import 'package:da1/src/core/errors/failure.dart';
import 'package:da1/src/features/shared/auth/data/datasources/auth_local_data_source.dart';
import 'package:da1/src/features/shared/auth/data/datasources/auth_remote_data_source.dart';
import 'package:da1/src/features/shared/auth/data/auth_repository.dart';
import 'package:da1/src/core/models/user.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:da1/src/config/api_config.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;
  final AuthLocalDataSource localDataSource;

  AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  @override
  Future<Either<Failure, User>> login({
    required String email,
    required String password,
  }) async {
    try {
      final loginResponse = await remoteDataSource.login(
        email: email,
        password: password,
      );

      await localDataSource.saveToken(loginResponse.accessToken);

      // ✅ Fetch complete user data with role after login
      final userResult = await getCurrentUser();

      return userResult.fold((failure) => Left(failure), (user) => Right(user));
    } on DioException catch (e) {
      return Left(
        ServerFailure(
          e.response?.statusCode == 401
              ? 'Incorrect email or password.'
              : 'Unable to sign in. Please try again.',
        ),
      );
    } on FormatException {
      return Left(ServerFailure('Could not read the session token.'));
    } catch (_) {
      return Left(ServerFailure('Something went wrong.'));
    }
  }

  @override
  Future<Either<Failure, void>> signUp({
    required String username,
    required String password,
    required String email,
    required String gender,
    required String birthDate,
  }) async {
    try {
      await remoteDataSource.signUp(
        username: username,
        password: password,
        email: email,
        gender: gender,
        birthDate: birthDate,
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'An unexpected error occurred.'));
    } catch (_) {
      return Left(ServerFailure('Something went wrong.'));
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    try {
      await remoteDataSource.logout();
      await localDataSource.deleteToken();
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'An unexpected error occurred.'));
    }
  }

  @override
  Future<Either<Failure, bool>> checkVerification(String email) async {
    try {
      final isVerified = await remoteDataSource.checkVerification(email);
      return Right(isVerified);
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'An unexpected error occurred.'));
    } catch (_) {
      return Left(ServerFailure('Something went wrong.'));
    }
  }

  @override
  Future<Either<Failure, User>> getCurrentUser() async {
    try {
      final userModel = await remoteDataSource.getCurrentUser();
      return Right(userModel.toEntity());
    } on DioException catch (e) {
      return Left(ServerFailure(e.message ?? 'An unexpected error occurred.'));
    } catch (_) {
      return Left(ServerFailure('Something went wrong.'));
    }
  }

  @override
  Future<Either<Failure, User>> loginWithGoogle() async {
    try {
      const redirectUrl = 'da1://login-callback/';
      final authUrl = Uri.parse(
        '${ApiConfig.baseUrl}auth/google/login?redirectUrl=$redirectUrl',
      );
      final launched = await launchUrl(
        authUrl,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        return Left(ServerFailure('Could not launch browser'));
      }

      return Left(ServerFailure('GOOGLE_AUTH_PENDING'));
    } catch (e) {
      return Left(
        ServerFailure('Failed to start Google sign-in: ${e.toString()}'),
      );
    }
  }

  Future<Either<Failure, User>> processGoogleToken(String token) async {
    try {
      await localDataSource.saveToken(token);

      // ✅ Fetch complete user data with role after Google login
      final userResult = await getCurrentUser();

      return userResult.fold((failure) => Left(failure), (user) => Right(user));
    } on FormatException {
      return Left(ServerFailure('Could not read the session token.'));
    } catch (_) {
      return Left(ServerFailure('Something went wrong.'));
    }
  }

  @override
  Future<bool> hasValidToken() async {
    try {
      final token = await localDataSource.getToken();
      if (token == null || token.isEmpty) {
        return false;
      }

      // Check if token is expired
      bool isExpired = JwtDecoder.isExpired(token);
      return !isExpired;
    } catch (e) {
      return false;
    }
  }
}
