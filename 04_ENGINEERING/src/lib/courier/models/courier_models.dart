import '../../core/config/app_config.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class CourierOrderItem {
  final String productId;
  final String name;
  final int quantity;

  CourierOrderItem({
    required this.productId,
    required this.name,
    required this.quantity,
  });
}

class CourierOrder {
  final String id;
  final String shortNumber;
  final String darkStoreId;
  final String? courierId;
  final String status;
  final String address;
  final String customerPhone;
  final String customerName;
  final double latitude;
  final double longitude;
  final double totalAmount;
  final DateTime? createdAt;
  final List<CourierOrderItem> items;
  final String deliveryComment;

  CourierOrder({
    required this.id,
    required this.shortNumber,
    this.darkStoreId = '',
    this.courierId,
    required this.status,
    required this.address,
    this.customerPhone = '',
    this.customerName = '',
    required this.latitude,
    required this.longitude,
    required this.totalAmount,
    this.createdAt,
    required this.items,
    this.deliveryComment = '',
  });

  bool get isUnassignedReady =>
      status == 'ready' && (courierId == null || courierId!.isEmpty);

  factory CourierOrder.fromJson(
    Map<String, dynamic> json,
    Map<String, String> namesCache,
  ) {
    final rawId = json['id']?.toString() ?? '';
    final shortId =
        rawId.length >= 6 ? 'DF-${rawId.substring(0, 6).toUpperCase()}' : rawId;
    final rawItems = (json['items'] as List?) ?? [];

    return CourierOrder(
      id: rawId,
      shortNumber: shortId,
      darkStoreId: json['dark_store_id']?.toString() ?? '',
      courierId: json['courier_id']?.toString(),
      status: json['status']?.toString() ?? 'ready',
      address: (json['delivery_address']?.toString().isNotEmpty ?? false)
          ? json['delivery_address'].toString()
          : 'Адрес не указан',
      deliveryComment: json['delivery_comment']?.toString() ?? '',
      customerPhone: json['customer_phone']?.toString() ?? '',
      customerName: json['customer_name']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 62.5477,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 113.9809,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
      items: rawItems.map((i) {
        final pid = i['product_id']?.toString() ?? '';
        final backendName = i['product_name']?.toString() ?? '';
        final title = backendName.isNotEmpty
            ? backendName
            : (namesCache[pid] ??
                (pid.length >= 6 ? 'Товар #${pid.substring(0, 6)}' : 'Товар'));
        return CourierOrderItem(
          productId: pid,
          name: title,
          quantity: (i['quantity'] as num?)?.toInt() ?? 1,
        );
      }).toList(),
    );
  }
}

class CourierApi {
  static String get baseUrl => AppConfig.apiBaseUrl;

  String? token;
  String courierName = '';
  String courierPhone = '';
  String homeDarkStoreId = '';
  Map<String, String> productNamesCache = {};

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
    if (role != 'courier') {
      throw Exception('У пользователя роль "$role", требуется "courier"');
    }
    token = data['access_token'];
    courierName = data['user']?['name']?.toString() ?? 'Курьер';
    homeDarkStoreId = data['user']?['home_dark_store_id']?.toString() ?? '';
    courierPhone = phone;

    await _loadCatalogNames();
  }

  Future<void> registerCandidateWithOtp(
      String phone, String code, String name) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/otp/verify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'phone': phone,
        'code': code.trim(),
        'name': name,
        'desired_role': 'courier',
      }),
    );
    if (res.statusCode != 201 && res.statusCode != 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(
        data['error'] ?? 'Ошибка регистрации (${res.statusCode})',
      );
    }
  }

  Future<void> _loadCatalogNames() async {
    try {
      final uri = homeDarkStoreId.isNotEmpty
          ? Uri.parse(
              '$baseUrl/catalog?lat=62.5477&lon=113.9809&dark_store_id=$homeDarkStoreId',
            )
          : Uri.parse('$baseUrl/catalog?lat=62.5477&lon=113.9809');
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        final List list = decoded is List
            ? decoded
            : (decoded['products'] ?? decoded['items'] ?? []);
        for (final p in list) {
          if (p['id'] != null && p['name'] != null) {
            productNamesCache[p['id'].toString()] = p['name'].toString();
          }
        }
      }
    } catch (_) {}
  }

  Future<List<CourierOrder>> fetchOrders() async {
    if (productNamesCache.isEmpty) {
      await _loadCatalogNames();
    }
    final res = await http.get(
      Uri.parse('$baseUrl/orders?limit=50&offset=0'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception(
        'Ошибка загрузки заказов (${res.statusCode}): ${res.body}',
      );
    }
    final List list = jsonDecode(utf8.decode(res.bodyBytes)) ?? [];
    final all =
        list.map((e) => CourierOrder.fromJson(e, productNamesCache)).toList();

    if (homeDarkStoreId.isNotEmpty) {
      return all
          .where(
              (o) => o.darkStoreId.isEmpty || o.darkStoreId == homeDarkStoreId)
          .toList();
    }
    return all;
  }

  Future<void> assignOrder(String orderId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/assign-courier'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(body['error'] ?? 'Не удалось взять заказ');
    }
  }

  Future<void> setOrderStatus(String orderId, String status) async {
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

  Future<Map<String, dynamic>> fetchOrderDetails(String orderId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/orders/$orderId/details'),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw Exception(
        'Не удалось загрузить историю заказа (${res.statusCode})',
      );
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }
}
