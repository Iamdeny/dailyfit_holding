import '../../core/config/app_config.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class ProductMeta {
  final String name;
  final String category;
  final String barcode;
  final String imageUrl;

  const ProductMeta({
    required this.name,
    this.category = '',
    this.barcode = '',
    this.imageUrl = '',
  });
}

class OrderItemModel {
  final String id;
  final String productId;
  final String name;
  final String category;
  final String barcode;
  final String imageUrl;
  final int quantity;
  final String status;
  final String cancelReason;
  bool isPicked;

  OrderItemModel({
    this.id = '',
    required this.productId,
    required this.name,
    this.category = '',
    this.barcode = '',
    this.imageUrl = '',
    required this.quantity,
    this.status = 'active',
    this.cancelReason = '',
    this.isPicked = false,
  });

  bool get isCancelled => status == 'cancelled';
}

class PickerOrder {
  final String id;
  final String shortNumber;
  final String status; // confirmed, assembling, ready
  final String darkStoreId;
  final DateTime createdAt;
  final List<OrderItemModel> items;

  PickerOrder({
    required this.id,
    required this.shortNumber,
    required this.status,
    this.darkStoreId = '',
    required this.createdAt,
    required this.items,
  });

  factory PickerOrder.fromJson(
    Map<String, dynamic> json,
    Map<String, ProductMeta> catalog,
  ) {
    final rawId = json['id']?.toString() ?? '';
    final shortId =
        rawId.length >= 6 ? 'DF-${rawId.substring(0, 6).toUpperCase()}' : rawId;
    final rawItems = (json['items'] as List?) ?? [];

    DateTime parsedCreated = DateTime.now();
    final rawDate = json['created_at']?.toString();
    if (rawDate != null && rawDate.isNotEmpty) {
      parsedCreated = DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now();
    }

    return PickerOrder(
      id: rawId,
      shortNumber: shortId,
      status: json['status']?.toString() ?? 'confirmed',
      darkStoreId: json['dark_store_id']?.toString() ?? '',
      createdAt: parsedCreated,
      items: rawItems.map((i) {
        final pid = i['product_id']?.toString() ?? '';
        final meta = catalog[pid];
        return OrderItemModel(
          id: i['id']?.toString() ?? '',
          productId: pid,
          name: meta?.name ??
              i['product_name']?.toString() ??
              'Товар (${pid.length >= 6 ? pid.substring(0, 6) : pid})',
          category: meta?.category ?? '',
          barcode: meta?.barcode ?? '',
          imageUrl: meta?.imageUrl ?? '',
          quantity: (i['quantity'] as num?)?.toInt() ?? 1,
          status: i['status']?.toString() ?? 'active',
          cancelReason: i['cancel_reason']?.toString() ?? '',
        );
      }).toList(),
    );
  }
}

class PickerApi {
  static String get baseUrl => AppConfig.apiBaseUrl;

  String? token;
  String staffPhone = '';
  String staffName = '';
  String activeDarkStoreId = '';
  String activeDarkStoreName = '';
  Map<String, ProductMeta> catalogMeta = {};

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
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception(data['error'] ?? 'Ошибка входа (${res.statusCode})');
    }
    final user = data['user'] as Map<String, dynamic>?;
    final role = user?['role']?.toString() ?? '';
    if (role != 'picker' && role != 'admin') {
      throw Exception('У пользователя роль "$role", требуется "picker"');
    }
    token = data['access_token']?.toString();
    staffPhone = phone;
    if (user != null) {
      staffName = user['name']?.toString() ?? '';
      activeDarkStoreId = user['home_dark_store_id']?.toString() ?? '';
    }

    await _resolveStoreIfNeeded();
    await loadCatalogMeta();
  }

  Future<void> _resolveStoreIfNeeded() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/dark-stores/resolve?lat=62.5477&lon=113.9809'),
      );
      if (res.statusCode == 200) {
        final store =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        if (activeDarkStoreId.isEmpty) {
          activeDarkStoreId = store['id']?.toString() ?? '';
        }
        if (activeDarkStoreId == store['id']?.toString()) {
          activeDarkStoreName = store['name']?.toString() ?? '';
        }
      }
    } catch (_) {}
  }

  Future<void> loadCatalogMeta() async {
    try {
      final uri = activeDarkStoreId.isNotEmpty
          ? Uri.parse(
              '$baseUrl/catalog?lat=62.5477&lon=113.9809&dark_store_id=$activeDarkStoreId',
            )
          : Uri.parse('$baseUrl/catalog?lat=62.5477&lon=113.9809');

      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        final List list = decoded is List
            ? decoded
            : (decoded['products'] ?? decoded['items'] ?? []);
        final updated = <String, ProductMeta>{};
        for (final p in list) {
          final id = p['id']?.toString() ?? '';
          final name = p['name']?.toString() ?? '';
          if (id.isNotEmpty && name.isNotEmpty) {
            updated[id] = ProductMeta(
              name: name,
              category: p['category']?.toString() ?? '',
              barcode: p['barcode']?.toString() ?? '',
              imageUrl: p['image_url']?.toString() ?? '',
            );
          }
        }
        catalogMeta = updated;
      }
    } catch (_) {}
  }

  Future<List<OrderItemModel>> fetchOrderItemsDetails(String orderId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/orders/$orderId/details'),
      headers: _headers,
    );
    if (res.statusCode != 200) return [];
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final List rawItems = (data['items'] as List?) ?? [];
    return rawItems.map((i) {
      final pid = i['product_id']?.toString() ?? '';
      final meta = catalogMeta[pid];
      return OrderItemModel(
        id: i['id']?.toString() ?? '',
        productId: pid,
        name: i['product_name']?.toString() ?? meta?.name ?? 'Товар',
        category: meta?.category ?? '',
        barcode: i['external_id']?.toString() ?? meta?.barcode ?? '',
        imageUrl: i['image_url']?.toString() ?? meta?.imageUrl ?? '',
        quantity: (i['quantity'] as num?)?.toInt() ?? 1,
        status: i['status']?.toString() ?? 'active',
        cancelReason: i['cancel_reason']?.toString() ?? '',
      );
    }).toList();
  }

  Future<List<PickerOrder>> fetchOrders() async {
    if (activeDarkStoreId.isEmpty) {
      await _resolveStoreIfNeeded();
    }
    if (catalogMeta.isEmpty) {
      await loadCatalogMeta();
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
    final all = <PickerOrder>[];

    for (final json in list) {
      final baseOrder = PickerOrder.fromJson(json, catalogMeta);
      if (activeDarkStoreId.isNotEmpty &&
          baseOrder.darkStoreId.isNotEmpty &&
          baseOrder.darkStoreId != activeDarkStoreId) {
        continue;
      }

      // Для заказов в сборке подгружаем точные ID и статусы позиций (active/cancelled)
      if (baseOrder.status == 'assembling') {
        final detailedItems = await fetchOrderItemsDetails(baseOrder.id);
        if (detailedItems.isNotEmpty) {
          all.add(
            PickerOrder(
              id: baseOrder.id,
              shortNumber: baseOrder.shortNumber,
              status: baseOrder.status,
              darkStoreId: baseOrder.darkStoreId,
              createdAt: baseOrder.createdAt,
              items: detailedItems,
            ),
          );
          continue;
        }
      }
      all.add(baseOrder);
    }

    return all;
  }

  Future<void> takeOrderToAssemble(String orderId) async {
    final assignRes = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/assign-picker'),
      headers: _headers,
    );
    if (assignRes.statusCode != 200) {
      throw Exception('Не удалось взять заказ: ${assignRes.body}');
    }
    final statusRes = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/status'),
      headers: _headers,
      body: jsonEncode({'status': 'assembling'}),
    );
    if (statusRes.statusCode != 200) {
      throw Exception('Не удалось сменить статус на сборку: ${statusRes.body}');
    }
  }

  Future<void> excludeOrderItem({
    required String orderId,
    required String itemId,
    required String reason,
    required bool markOutOfStock,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/picker/orders/$orderId/items/$itemId/exclude'),
      headers: _headers,
      body: jsonEncode({
        'reason': reason,
        'mark_out_of_stock': markOutOfStock,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Не удалось исключить позицию: ${res.body}');
    }
  }

  Future<void> markOrderReady(String orderId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/status'),
      headers: _headers,
      body: jsonEncode({'status': 'ready'}),
    );
    if (res.statusCode != 200) {
      throw Exception('Не удалось завершить сборку: ${res.body}');
    }
  }
}
