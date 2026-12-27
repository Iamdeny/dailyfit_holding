class DarkStoreModel {
  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final int deliveryRadiusM;
  final bool isActive;
  final String openTime;
  final String closeTime;
  final double freeDeliveryThreshold;
  final int busyExtraMinutes;
  final DateTime? busyUntil;

  DarkStoreModel({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.deliveryRadiusM,
    required this.isActive,
    this.openTime = '08:00',
    this.closeTime = '23:00',
    this.freeDeliveryThreshold = 1000.0,
    this.busyExtraMinutes = 0,
    this.busyUntil,
  });

  bool get isBusyNow =>
      busyExtraMinutes > 0 &&
      busyUntil != null &&
      busyUntil!.isAfter(DateTime.now());

  factory DarkStoreModel.fromJson(Map<String, dynamic> json) {
    return DarkStoreModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      deliveryRadiusM: (json['delivery_radius_m'] as num?)?.toInt() ?? 5000,
      isActive: json['is_active'] == true,
      openTime: json['open_time']?.toString().isNotEmpty == true
          ? json['open_time'].toString()
          : '08:00',
      closeTime: json['close_time']?.toString().isNotEmpty == true
          ? json['close_time'].toString()
          : '23:00',
      freeDeliveryThreshold:
          (json['free_delivery_threshold'] as num?)?.toDouble() ?? 1000.0,
      busyExtraMinutes: (json['busy_extra_minutes'] as num?)?.toInt() ?? 0,
      busyUntil: json['busy_until'] != null
          ? DateTime.tryParse(json['busy_until'].toString())?.toLocal()
          : null,
    );
  }
}

class AdminProductModel {
  final String id;
  final String externalId;
  final String barcode;
  final String name;
  final String description;
  final String category;
  final double price;
  final String imageUrl;
  int quantity;
  final bool isActive;
  final int reservedQuantity;
  DateTime? snoozedUntil;

  AdminProductModel({
    required this.id,
    required this.externalId,
    required this.barcode,
    required this.name,
    required this.description,
    required this.category,
    required this.price,
    required this.imageUrl,
    required this.quantity,
    required this.isActive,
    this.reservedQuantity = 0,
    this.snoozedUntil,
  });

  bool get isSnoozed =>
      snoozedUntil != null && snoozedUntil!.isAfter(DateTime.now());

  int get freeQuantity => (quantity - reservedQuantity).clamp(0, 999999);

  factory AdminProductModel.fromJson(Map<String, dynamic> json) {
    return AdminProductModel(
      id: json['id']?.toString() ?? '',
      externalId: json['external_id']?.toString() ?? '',
      barcode: json['barcode']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      imageUrl: json['image_url']?.toString() ?? '',
      quantity: (json['available_quantity'] as num?)?.toInt() ?? 0,
      reservedQuantity: (json['reserved_quantity'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] != false,
      snoozedUntil: json['snoozed_until'] != null
          ? DateTime.tryParse(json['snoozed_until'].toString())?.toLocal()
          : null,
    );
  }
}

class AdminUserModel {
  final String id;
  final String phone;
  final String name;
  final String role;
  final bool isActive;
  final String? homeDarkStoreId;

  AdminUserModel({
    required this.id,
    required this.phone,
    required this.name,
    required this.role,
    required this.isActive,
    this.homeDarkStoreId,
  });

  factory AdminUserModel.fromJson(Map<String, dynamic> json) {
    return AdminUserModel(
      id: json['id']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      role: json['role']?.toString() ?? 'customer',
      isActive: json['is_active'] == true,
      homeDarkStoreId: json['home_dark_store_id']?.toString(),
    );
  }
}

class AdminOrderItem {
  final String productId;
  final int quantity;

  AdminOrderItem({required this.productId, required this.quantity});
}

class AdminOrderModel {
  final String id;
  final String shortNumber;
  final String darkStoreId;
  final String userId;
  final String? pickerId;
  final String? courierId;
  final String status;
  final String address;
  final double totalAmount;
  final List<AdminOrderItem> items;
  final DateTime? createdAt;

  AdminOrderModel({
    required this.id,
    required this.shortNumber,
    required this.darkStoreId,
    required this.userId,
    this.pickerId,
    this.courierId,
    this.createdAt,
    required this.status,
    required this.address,
    required this.totalAmount,
    required this.items,
  });

  factory AdminOrderModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id']?.toString() ?? '';
    final shortId =
        rawId.length >= 6 ? 'DF-${rawId.substring(0, 6).toUpperCase()}' : rawId;
    final rawItems = (json['items'] as List?) ?? [];

    return AdminOrderModel(
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
      id: rawId,
      shortNumber: shortId,
      darkStoreId: json['dark_store_id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      pickerId: json['picker_id']?.toString(),
      courierId: json['courier_id']?.toString(),
      status: json['status']?.toString() ?? 'created',
      address: (json['delivery_address']?.toString().isNotEmpty ?? false)
          ? json['delivery_address'].toString()
          : 'Адрес не указан',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      items: rawItems
          .map((i) => AdminOrderItem(
                productId: i['product_id']?.toString() ?? '',
                quantity: (i['quantity'] as num?)?.toInt() ?? 1,
              ))
          .toList(),
    );
  }
}

class OrderReceiptItem {
  final String id;
  final String productId;
  final String productName;
  final String externalId;
  final String imageUrl;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final String status; // 'active' или 'cancelled'
  final String? cancelReason;

  OrderReceiptItem({
    this.id = '',
    required this.productId,
    required this.productName,
    required this.externalId,
    required this.imageUrl,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.status = 'active',
    this.cancelReason,
  });

  bool get isCancelled => status == 'cancelled';
}

class OrderTimelineItem {
  final String eventType;
  final DateTime createdAt;

  OrderTimelineItem({required this.eventType, required this.createdAt});
}

class OrderDetailsModel {
  final String orderId;
  final List<OrderReceiptItem> items;
  final List<OrderTimelineItem> timeline;

  OrderDetailsModel({
    required this.orderId,
    required this.items,
    required this.timeline,
  });

  factory OrderDetailsModel.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];
    final rawEvents = (json['timeline'] as List?) ?? [];
    return OrderDetailsModel(
      orderId: json['order_id']?.toString() ?? '',
      items: rawItems
          .map((e) => OrderReceiptItem(
                productId: e['product_id']?.toString() ?? '',
                productName: e['product_name']?.toString() ?? 'Товар',
                externalId: e['external_id']?.toString() ?? '',
                imageUrl: e['image_url']?.toString() ?? '',
                quantity: (e['quantity'] as num?)?.toInt() ?? 1,
                unitPrice: (e['unit_price'] as num?)?.toDouble() ?? 0.0,
                totalPrice: (e['total_price'] as num?)?.toDouble() ?? 0.0,
                id: e['id']?.toString() ?? '',
                status: e['status']?.toString() ?? 'active',
                cancelReason: e['cancel_reason']?.toString(),
              ))
          .toList(),
      timeline: rawEvents
          .map((e) => OrderTimelineItem(
                eventType: e['event_type']?.toString() ?? '',
                createdAt: DateTime.tryParse(e['created_at']?.toString() ?? '')
                        ?.toLocal() ??
                    DateTime.now(),
              ))
          .toList(),
    );
  }
}

class TopProductItem {
  final String name;
  final int quantity;
  final double revenue;

  TopProductItem({
    required this.name,
    required this.quantity,
    required this.revenue,
  });
}

class InsightsModel {
  final double deliveredRevenue;
  final double activeRevenue;
  final int deliveredCount;
  final int activeCount;
  final int cancelledCount;
  final double cancelledAmount;
  final double averageCheck;
  final double cancelRatePct;
  final int excludedItemsCount;
  final double excludedItemsAmount;
  final List<TopProductItem> topProducts;

  InsightsModel({
    required this.deliveredRevenue,
    required this.activeRevenue,
    required this.deliveredCount,
    required this.activeCount,
    required this.cancelledCount,
    required this.cancelledAmount,
    required this.averageCheck,
    required this.cancelRatePct,
    this.excludedItemsCount = 0,
    this.excludedItemsAmount = 0.0,
    required this.topProducts,
  });

  factory InsightsModel.fromJson(Map<String, dynamic> json) {
    final rawTop = (json['top_products'] as List?) ?? [];
    return InsightsModel(
      deliveredRevenue: (json['delivered_revenue'] as num?)?.toDouble() ?? 0.0,
      activeRevenue: (json['active_revenue'] as num?)?.toDouble() ?? 0.0,
      deliveredCount: (json['delivered_count'] as num?)?.toInt() ?? 0,
      activeCount: (json['active_count'] as num?)?.toInt() ?? 0,
      cancelledCount: (json['cancelled_count'] as num?)?.toInt() ?? 0,
      cancelledAmount: (json['cancelled_amount'] as num?)?.toDouble() ?? 0.0,
      averageCheck: (json['average_check'] as num?)?.toDouble() ?? 0.0,
      cancelRatePct: (json['cancel_rate_pct'] as num?)?.toDouble() ?? 0.0,
      excludedItemsCount: (json['excluded_items_count'] as num?)?.toInt() ?? 0,
      excludedItemsAmount:
          (json['excluded_items_amount'] as num?)?.toDouble() ?? 0.0,
      topProducts: rawTop
          .map((e) => TopProductItem(
                name: e['name']?.toString() ?? 'Товар',
                quantity: (e['quantity'] as num?)?.toInt() ?? 0,
                revenue: (e['revenue'] as num?)?.toDouble() ?? 0.0,
              ))
          .toList(),
    );
  }
}
