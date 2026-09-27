import 'package:da1/src/config/api_config.dart';
import 'package:da1/src/features/shared/auth/data/datasources/auth_local_data_source.dart';
import 'package:da1/src/features/user/home/domain/health_alert.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class HealthAlertRepository {
  late final Dio _dio;
  final AuthLocalDataSource _localDataSource;

  HealthAlertRepository({AuthLocalDataSource? localDataSource})
    : _localDataSource =
          localDataSource ??
          AuthLocalDataSourceImpl(storage: const FlutterSecureStorage()) {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _localDataSource.getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
      ),
    );
  }

  Future<void> logHealthMetrics({
    required String date,
    int? avgHeartRateBpm,
    int? restingHeartRateBpm,
    double? sleepDurationHours,
    int? sleepQuality,
  }) async {
    final body = <String, dynamic>{};
    if (avgHeartRateBpm != null) body['avg_heart_rate_bpm'] = avgHeartRateBpm;
    if (restingHeartRateBpm != null) {
      body['resting_heart_rate_bpm'] = restingHeartRateBpm;
    }
    if (sleepDurationHours != null) {
      body['sleep_duration_hours'] = sleepDurationHours;
    }
    if (sleepQuality != null) body['sleep_quality'] = sleepQuality;

    if (body.isEmpty) throw Exception('Please fill in at least one field.');

    try {
      await _dio.patch(
        '/daily-logs/date/$date/health-metrics',
        data: body,
        options: Options(
          contentType: 'application/json',
          headers: {'Accept': 'application/json'},
        ),
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final serverMsg =
          e.response?.data is Map
              ? e.response?.data['message']?.toString()
              : null;
      final errMsg =
          statusCode == 404
              ? 'Endpoint not found. Please check your server configuration.'
              : serverMsg ??
                  'Failed to log health metrics (${statusCode ?? 'no response'})';
      throw Exception(errMsg);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  Future<HealthAlertData> getHealthAlert() async {
    try {
      final response = await _dio.get('/recommendations/health-alert');
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data['data'] as Map<String, dynamic>;
        return HealthAlertData.fromJson(data);
      }
      throw Exception('Failed to load health alert');
    } on DioException catch (e) {
      final errMsg =
          e.response?.data?['message']?.toString() ??
          'Failed to load health alert';
      throw Exception(errMsg);
    } catch (e) {
      throw Exception(e.toString());
    }
  }
}
