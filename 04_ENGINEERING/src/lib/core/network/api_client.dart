import 'package:dio/dio.dart';

class ApiClient {
  late final Dio dio;
  String? accessToken;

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
          final darkStoreId = getDarkStoreId?.call();
          if (darkStoreId != null) {
            options.headers['X-DarkStore-ID'] = darkStoreId;
          }
          if (accessToken != null && accessToken!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $accessToken';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) {
          return handler.next(error);
        },
      ),
    );
  }
}
