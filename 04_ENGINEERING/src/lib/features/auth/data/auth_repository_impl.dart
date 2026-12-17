import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/phone_formatter.dart';
import '../domain/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final ApiClient apiClient;
  User? _currentUser;

  AuthRepositoryImpl({required this.apiClient});

  @override
  User? get currentUser => _currentUser;

  Future<User?> _authenticate(
    String endpoint,
    String rawPhone, {
    String name = '',
  }) async {
    final phone = PhoneUtils.normalize(rawPhone);
    if (phone.length < 11) {
      throw Exception('Введите корректный номер телефона (11 цифр)');
    }

    try {
      final response = await apiClient.dio.post(
        endpoint,
        data: {
          'phone': phone,
          if (name.isNotEmpty) 'name': name,
        },
      );

      final data = response.data as Map<String, dynamic>;
      final token = data['access_token'] as String;
      final userJson = (data['user'] as Map<String, dynamic>?) ?? {};

      apiClient.accessToken = token;

      _currentUser = User(
        id: userJson['id']?.toString() ?? phone,
        phone: userJson['phone']?.toString() ?? phone,
        appMetadata: {'role': userJson['role'] ?? 'customer'},
        userMetadata: userJson,
        aud: 'authenticated',
        createdAt: userJson['created_at']?.toString() ??
            DateTime.now().toIso8601String(),
      );

      return _currentUser;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 404) {
        throw Exception('Пользователь не найден. Нажмите «Регистрация»');
      }
      final msg = e.response?.data?.toString() ?? e.message ?? 'Ошибка сети';
      throw Exception(msg.trim());
    }
  }

  @override
  Future<User?> signIn({required String email, required String password}) {
    return _authenticate('/api/v1/auth/dev/login', email);
  }

  @override
  Future<User?> signUp({required String email, required String password}) {
    return _authenticate(
      '/api/v1/auth/dev/register',
      email,
      name: password.trim(),
    );
  }

  @override
  Future<void> signOut() async {
    apiClient.accessToken = null;
    _currentUser = null;
  }
}
