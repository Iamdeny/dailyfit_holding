import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/phone_formatter.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final ApiClient apiClient;
  AppUser? _currentUser;

  AuthRepositoryImpl({required this.apiClient});

  @override
  AppUser? get currentUser => _currentUser;

  /// Запрашивает 4-значный OTP-код на номер телефона.
  /// Возвращает строку с тестовым кодом, если сервер в режиме OTP_PROVIDER=dev, иначе null.
  Future<String?> requestOtp(String rawPhone) async {
    final phone = PhoneUtils.normalize(rawPhone);
    if (phone.length < 11) {
      throw Exception('Введите корректный номер телефона (11 цифр)');
    }

    try {
      final response = await apiClient.dio.post(
        '/api/v1/auth/otp/request',
        data: {'phone': phone},
      );
      final data = response.data as Map<String, dynamic>;
      return data['dev_code']?.toString();
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response?.data['error']?.toString() ?? 'Ошибка отправки кода')
          : (e.response?.data?.toString() ?? e.message ?? 'Ошибка сети');
      throw Exception(msg.trim());
    }
  }

  Future<AppUser?> verifyOtp({
    required String rawPhone,
    required String code,
    String name = '',
    String desiredRole = '',
  }) async {
    final phone = PhoneUtils.normalize(rawPhone);
    if (phone.length < 11) {
      throw Exception('Введите корректный номер телефона (11 цифр)');
    }
    if (code.trim().length < 4) {
      throw Exception('Введите 4-значный код подтверждения');
    }

    try {
      final response = await apiClient.dio.post(
        '/api/v1/auth/otp/verify',
        data: {
          'phone': phone,
          'code': code.trim(),
          if (name.trim().isNotEmpty) 'name': name.trim(),
          if (desiredRole.isNotEmpty) 'desired_role': desiredRole,
        },
      );

      final data = response.data as Map<String, dynamic>;
      final token = data['access_token']?.toString() ?? '';
      final userJson = (data['user'] as Map<String, dynamic>?) ?? {};

      if (token.isNotEmpty) {
        apiClient.accessToken = token;
      }

      _currentUser = AppUser(
        id: userJson['id']?.toString() ?? phone,
        phone: userJson['phone']?.toString() ?? phone,
        name: userJson['name']?.toString() ?? '',
        role: userJson['role']?.toString() ?? 'customer',
        createdAt: DateTime.tryParse(
              userJson['created_at']?.toString() ?? '',
            ) ??
            DateTime.now(),
      );

      return _currentUser;
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response?.data['error']?.toString() ?? 'Неверный код')
          : (e.response?.data?.toString() ?? e.message ?? 'Ошибка сети');
      throw Exception(msg.trim());
    }
  }

  @override
  Future<AppUser?> signIn({required String email, required String password}) {
    // email = phone, password = 4-значный OTP-код
    return verifyOtp(rawPhone: email, code: password);
  }

  @override
  Future<AppUser?> signUp({required String email, required String password}) {
    // password передаётся в формате "code|name"
    final parts = password.split('|');
    final code = parts.first.trim();
    final name = parts.length > 1 ? parts.sublist(1).join('|').trim() : '';
    return verifyOtp(rawPhone: email, code: code, name: name);
  }

  @override
  Future<void> signOut() async {
    apiClient.accessToken = null;
    _currentUser = null;
  }
}
