// lib/core/network/api_client.dart
import 'package:dio/dio.dart';

class ApiClient {
  late final Dio dio;

  ApiClient({required String baseUrl, String? Function()? getDarkStoreId}) {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Прокидываем dark_store_id в заголовки всех запросов
          final darkStoreId = getDarkStoreId?.call();
          if (darkStoreId != null) {
            options.headers['X-DarkStore-ID'] = darkStoreId;
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) {
          // Централизованная обработка системных ошибок (500, 401, timeout)
          return handler.next(error);
        },
      ),
    );
  }
}
