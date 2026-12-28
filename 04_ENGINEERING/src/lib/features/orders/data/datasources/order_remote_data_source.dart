import 'package:dio/dio.dart';

class StockConflict {
  final String productId;
  final String productName;
  final int requestedQty;
  final int availableQty;

  const StockConflict({
    required this.productId,
    required this.productName,
    required this.requestedQty,
    required this.availableQty,
  });
}

class OrderRemoteDataSource {
  final Dio dio;

  const OrderRemoteDataSource(this.dio);

  Future<List<StockConflict>> validateCartStock({
    required double latitude,
    required double longitude,
    required List<Map<String, dynamic>> cartItems,
  }) async {
    final res = await dio.get(
      '/api/v1/catalog',
      queryParameters: {'lat': latitude, 'lon': longitude},
    );

    final rawData = res.data;
    final List<dynamic> products = rawData is List
        ? rawData
        : (rawData is Map
            ? ((rawData['items'] ?? rawData['products'] ?? []) as List)
            : []);

    final catalogMap = <String, Map<String, dynamic>>{};
    for (final p in products) {
      final m = Map<String, dynamic>.from(p as Map);
      final id = m['id']?.toString() ?? '';
      if (id.isNotEmpty) catalogMap[id] = m;
    }

    final conflicts = <StockConflict>[];
    for (final item in cartItems) {
      final id = item['product_id']?.toString() ?? '';
      final name = item['product_name']?.toString() ?? 'Товар';
      final reqQty = (item['quantity'] as num?)?.toInt() ?? 1;

      final prod = catalogMap[id];
      final avail = prod == null
          ? 0
          : ((prod['available_quantity'] as num?)?.toInt() ?? 99);

      if (prod == null || avail < reqQty) {
        conflicts.add(StockConflict(
          productId: id,
          productName: prod?['name']?.toString() ?? name,
          requestedQty: reqQty,
          availableQty: avail,
        ));
      }
    }
    return conflicts;
  }

  Future<Map<String, dynamic>> createOrder({
    required double latitude,
    required double longitude,
    required String address,
    required String deliveryComment,
    required List<Map<String, dynamic>> items,
  }) async {
    final response = await dio.post(
      '/api/v1/orders',
      data: {
        'latitude': latitude,
        'longitude': longitude,
        'delivery_address':
            address.trim().isNotEmpty ? address.trim() : 'Ваш адрес доставки',
        'delivery_comment': deliveryComment.trim(),
        'idempotency_key': 'mobile-${DateTime.now().millisecondsSinceEpoch}',
        'items': items,
      },
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getOrder(String orderId) async {
    final res = await dio.get('/api/v1/orders/$orderId');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> getOrderDetails(String orderId) async {
    final res = await dio.get('/api/v1/orders/$orderId/details');
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<List<Map<String, dynamic>>> listMyOrders() async {
    final res = await dio.get('/api/v1/orders');
    final rawList = res.data;
    final List<dynamic> list = rawList is List
        ? rawList
        : (rawList is Map
            ? ((rawList['items'] ?? rawList['orders'] ?? []) as List)
            : []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> cancelOrder(String orderId) async {
    await dio.post('/api/v1/orders/$orderId/cancel');
  }
}
