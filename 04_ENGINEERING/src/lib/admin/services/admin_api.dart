import '../../core/config/app_config.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/admin_models.dart';

class AdminApi {
  static String get baseUrl => AppConfig.apiBaseUrl;
  String? token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<String?> requestOtp(String phone) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/otp/request'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phone': phone}),
    );
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode != 200) {
      throw Exception(
          data['error'] ?? 'Ошибка отправки кода (${res.statusCode})');
    }
    return data['dev_code']?.toString();
  }

  Future<void> verifyOtp(String phone, String code) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/otp/verify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phone': phone, 'code': code.trim()}),
    );
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception(data['error'] ?? 'Ошибка входа (${res.statusCode})');
    }
    final role = data['user']?['role']?.toString() ?? '';
    if (role != 'admin') {
      throw Exception('У пользователя роль "$role", требуется "admin"');
    }
    token = data['access_token'];
  }

  Future<List<DarkStoreModel>> fetchDarkStores() async {
    final res = await http.get(
      Uri.parse('$baseUrl/admin/dark-stores'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка загрузки складов: ${res.body}');
    }
    final List list = jsonDecode(utf8.decode(res.bodyBytes)) ?? [];
    return list.map((e) => DarkStoreModel.fromJson(e)).toList();
  }

  Future<void> createDarkStore({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required int radiusM,
    required bool isActive,
    String openTime = '08:00',
    String closeTime = '23:00',
    double freeDeliveryThreshold = 1000.0,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/dark-stores'),
      headers: _headers,
      body: jsonEncode({
        'name': name,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'delivery_radius_m': radiusM,
        'is_active': isActive,
        'open_time': openTime,
        'close_time': closeTime,
        'free_delivery_threshold': freeDeliveryThreshold,
      }),
    );
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception('Ошибка создания склада: ${res.body}');
    }
  }

  Future<void> updateDarkStore(DarkStoreModel store) async {
    final res = await http.put(
      Uri.parse('$baseUrl/admin/dark-stores/${store.id}'),
      headers: _headers,
      body: jsonEncode({
        'name': store.name,
        'address': store.address,
        'latitude': store.latitude,
        'longitude': store.longitude,
        'delivery_radius_m': store.deliveryRadiusM,
        'is_active': store.isActive,
        'open_time': store.openTime,
        'close_time': store.closeTime,
        'free_delivery_threshold': store.freeDeliveryThreshold,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка обновления даркстора: ${res.body}');
    }
  }

  Future<void> setDarkStoreBusyMode({
    required String darkStoreId,
    required int extraMinutes,
    required int durationHours,
  }) async {
    final res = await http.put(
      Uri.parse('$baseUrl/admin/dark-stores/$darkStoreId/busy-mode'),
      headers: _headers,
      body: jsonEncode({
        'extra_minutes': extraMinutes,
        'duration_hours': durationHours,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка переключения режима Час-пик: ${res.body}');
    }
  }

  Future<List<AdminProductModel>> fetchProducts(String darkStoreId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/admin/products?dark_store_id=$darkStoreId'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка загрузки товаров: ${res.body}');
    }
    final List list = jsonDecode(utf8.decode(res.bodyBytes)) ?? [];
    return list.map((e) => AdminProductModel.fromJson(e)).toList();
  }

  Future<void> setInventory(
      String darkStoreId, String productId, int quantity) async {
    final res = await http.put(
      Uri.parse('$baseUrl/admin/dark-stores/$darkStoreId/inventory'),
      headers: _headers,
      body: jsonEncode({'product_id': productId, 'quantity': quantity}),
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка обновления остатка: ${res.body}');
    }
  }

  Future<void> snoozeProduct({
    required String darkStoreId,
    required String productId,
    int durationHours = 0,
    bool untilEndOfDay = false,
  }) async {
    final res = await http.put(
      Uri.parse('$baseUrl/admin/dark-stores/$darkStoreId/snooze'),
      headers: _headers,
      body: jsonEncode({
        'product_id': productId,
        'duration_hours': durationHours,
        'until_end_of_day': untilEndOfDay,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка установки паузы: ${res.body}');
    }
  }

  Future<void> updateProduct(AdminProductModel p) async {
    final res = await http.put(
      Uri.parse('$baseUrl/admin/products/${p.id}'),
      headers: _headers,
      body: jsonEncode({
        'external_id': p.externalId,
        'barcode': p.barcode,
        'name': p.name,
        'description': p.description,
        'category': p.category,
        'price': p.price,
        'image_url': p.imageUrl,
        'is_active': p.isActive,
      }),
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(body['error'] ?? 'Ошибка сохранения товара');
    }
  }

  Future<int> bulkSync(
      String darkStoreId, List<Map<String, dynamic>> items) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/sync/bulk'),
      headers: _headers,
      body: jsonEncode({'dark_store_id': darkStoreId, 'items': items}),
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка синхронизации: ${res.body}');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return (data['synced'] as num?)?.toInt() ?? 0;
  }

  Future<List<AdminUserModel>> fetchUsers() async {
    final res = await http.get(
      Uri.parse('$baseUrl/admin/users'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка загрузки команды: ${res.body}');
    }
    final List list = jsonDecode(utf8.decode(res.bodyBytes)) ?? [];
    return list.map((e) => AdminUserModel.fromJson(e)).toList();
  }

  Future<void> upsertStaff({
    required String phone,
    required String name,
    required String role,
    required bool isActive,
    String? homeDarkStoreId,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/users'),
      headers: _headers,
      body: jsonEncode({
        'phone': phone,
        'name': name,
        'role': role,
        'is_active': isActive,
        if (homeDarkStoreId != null && homeDarkStoreId.isNotEmpty)
          'home_dark_store_id': homeDarkStoreId,
      }),
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(body['error'] ?? 'Ошибка сохранения сотрудника');
    }
  }

  Future<Map<String, String>> fetchPublicCatalogNames() async {
    final map = <String, String>{};
    try {
      final stores = await fetchDarkStores();
if (stores.isEmpty) return map;
final res = await http.get(
Uri.parse('$baseUrl/admin/products?dark_store_id=${stores.first.id}'),
headers: _headers,
);
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        final List list = decoded is List
            ? decoded
            : (decoded['products'] ?? decoded['items'] ?? []);
        for (final p in list) {
          if (p['id'] != null && p['name'] != null) {
            map[p['id'].toString()] = p['name'].toString();
          }
        }
      }
    } catch (_) {}
    return map;
  }

  Future<List<AdminOrderModel>> fetchOrders() async {
    final res = await http.get(
      Uri.parse('$baseUrl/orders?limit=100&offset=0'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка загрузки заказов: ${res.body}');
    }
    final List list = jsonDecode(utf8.decode(res.bodyBytes)) ?? [];
    return list.map((e) => AdminOrderModel.fromJson(e)).toList();
  }

  Future<void> cancelOrder(String orderId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/cancel'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(body['error'] ?? 'Не удалось отменить заказ');
    }
  }

  Future<void> cancelOrderItem({
    required String orderId,
    required String itemId,
    required String reason,
    required bool markOutOfStock,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/orders/$orderId/items/$itemId/cancel'),
      headers: _headers,
      body: jsonEncode({
        'reason': reason,
        'mark_out_of_stock': markOutOfStock,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception(
        'Ошибка исключения позиции (${res.statusCode}): ${res.body}',
      );
    }
  }

  Future<void> reassignOrderStaff({
    required String orderId,
    String? pickerId,
    String? courierId,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/orders/$orderId/reassign'),
      headers: _headers,
      body: jsonEncode({
        if (pickerId != null) 'picker_id': pickerId,
        if (courierId != null) 'courier_id': courierId,
      }),
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(body['error'] ?? 'Не удалось обновить исполнителя');
    }
  }

  Future<void> changeOrderStatus(String orderId, String status) async {
    final res = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/status'),
      headers: _headers,
      body: jsonEncode({'status': status}),
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(body['error'] ?? 'Не удалось сменить статус');
    }
  }

  Future<InsightsModel> fetchInsights(
      {String darkStoreId = '', int days = 0}) async {
    final uri = Uri.parse(
        '$baseUrl/admin/insights?dark_store_id=$darkStoreId&days=$days');
    final res = await http.get(uri, headers: _headers);
    if (res.statusCode != 200) {
      throw Exception('Ошибка загрузки аналитики: ${res.body}');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return InsightsModel.fromJson(data);
  }

  Future<OrderDetailsModel> fetchOrderDetails(String orderId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/admin/orders/$orderId/details'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка загрузки деталей заказа: ${res.body}');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return OrderDetailsModel.fromJson(data);
  }

  Future<Map<String, dynamic>> fetchStaffStats(String userId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/admin/users/$userId/stats'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception('Не удалось загрузить статистику сотрудника');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }
}
