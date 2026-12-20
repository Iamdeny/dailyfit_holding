import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:async';

void main() {
  runApp(const DailyFoodAdminApp());
}

class WoltColors {
  static const Color primary = Color(0xFF009DE0);
  static const Color primaryLight = Color(0xFFE5F6FD);
  static const Color background = Color(0xFFF6F7F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE4E7EB);
  static const Color textMain = Color(0xFF202125);
  static const Color textSecondary = Color(0xFF6E7179);
  static const Color statusReadyBg = Color(0xFFE6F7ED);
  static const Color statusReadyText = Color(0xFF0F8A4B);
  static const Color statusOffBg = Color(0xFFFEECEB);
  static const Color statusOffText = Color(0xFFD92D20);
}

class AdminApi {
  static const String baseUrl = 'http://localhost:8080/api/v1';
  String? token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<void> login(String phone) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/dev/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phone': phone}),
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка входа (${res.statusCode}): ${res.body}');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    final role = data['user']?['role']?.toString() ?? '';
    if (role != 'admin') {
      throw Exception('У пользователя роль "$role", требуется "admin"');
    }
    token = data['access_token'];
  }

  Future<List<DarkStoreModel>> fetchDarkStores() async {
    final res = await http.get(Uri.parse('$baseUrl/admin/dark-stores'),
        headers: _headers);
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
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Ошибка обновления склада: ${res.body}');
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
      final res = await http.get(Uri.parse('$baseUrl/catalog'));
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

  Future<void> reassignOrderStaff({
    required String orderId,
    String? pickerId,
    String? courierId,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/admin/orders/$orderId/reassign'),
      headers: _headers,
      body: jsonEncode({
        if (pickerId != null && pickerId.isNotEmpty) 'picker_id': pickerId,
        if (courierId != null && courierId.isNotEmpty) 'courier_id': courierId,
      }),
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      throw Exception(body['error'] ?? 'Не удалось назначить исполнителя');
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
}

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
  });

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
  });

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
      isActive: json['is_active'] != false,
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
  final String productId;
  final String productName;
  final String externalId;
  final String imageUrl;
  final int quantity;
  final double unitPrice;
  final double totalPrice;

  OrderReceiptItem({
    required this.productId,
    required this.productName,
    required this.externalId,
    required this.imageUrl,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
  });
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

  TopProductItem(
      {required this.name, required this.quantity, required this.revenue});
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

class DailyFoodAdminApp extends StatelessWidget {
  const DailyFoodAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DailyFood Back-Office',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: WoltColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: WoltColors.primary),
        useMaterial3: true,
      ),
      home: const AdminLoginScreen(),
    );
  }
}

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => AdminLoginScreenState();
}

class AdminLoginScreenState extends State<AdminLoginScreen> {
  final TextEditingController phoneCtrl =
      TextEditingController(text: '79990000001');
  final AdminApi api = AdminApi();
  bool isLoading = false;
  String? errorText;

  Future<void> handleLogin() async {
    setState(() {
      isLoading = true;
      errorText = null;
    });
    try {
      await api.login(phoneCtrl.text.trim());
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => AdminShellScreen(api: api)),
      );
    } catch (e) {
      setState(() => errorText = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: WoltColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: WoltColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                        color: WoltColors.primary,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Text('DailyFood',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 10),
                  const Text('Merchant Portal',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: WoltColors.textSecondary)),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Панель управления',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('Вход для администратора сети дарксторов',
                  style: TextStyle(color: WoltColors.textSecondary)),
              const SizedBox(height: 20),
              TextField(
                controller: phoneCtrl,
                decoration: InputDecoration(
                  labelText: 'Телефон администратора',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 12),
                Text(errorText!,
                    style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: WoltColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: isLoading ? null : handleLogin,
                  child: isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Text('Войти в админку',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminShellScreen extends StatefulWidget {
  final AdminApi api;
  const AdminShellScreen({super.key, required this.api});

  @override
  State<AdminShellScreen> createState() => AdminShellScreenState();
}

class AdminShellScreenState extends State<AdminShellScreen> {
  int navIndex = 2; // Открываем сразу Каталог и остатки
  List<DarkStoreModel> stores = [];
  String? selectedStoreId;
  bool isLoadingStores = true;

  @override
  void initState() {
    super.initState();
    loadStores();
  }

  Future<void> loadStores() async {
    setState(() => isLoadingStores = true);
    try {
      final list = await widget.api.fetchDarkStores();
      setState(() {
        stores = list;
        if (stores.isNotEmpty &&
            (selectedStoreId == null ||
                !stores.any((s) => s.id == selectedStoreId))) {
          selectedStoreId = stores.first.id;
        }
        isLoadingStores = false;
      });
    } catch (e) {
      setState(() => isLoadingStores = false);
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 240,
            color: WoltColors.surface,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: WoltColors.primary,
                          borderRadius: BorderRadius.circular(8)),
                      child: const Text('DailyFood',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                    ),
                    const SizedBox(width: 8),
                    const Text('Merchant',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: WoltColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 28),
                buildNavButton(0, Icons.storefront_outlined, 'Дарксторы'),
                const SizedBox(height: 8),
                buildNavButton(1, Icons.inventory_2_outlined, 'Меню и остатки'),
                const SizedBox(height: 8),
                buildNavButton(2, Icons.badge_outlined, 'Команда'),
                const SizedBox(height: 8),
                buildNavButton(3, Icons.receipt_long_outlined, 'Заказы'),
                const SizedBox(height: 8),
                buildNavButton(4, Icons.insights_outlined, 'Аналитика'),
              ],
            ),
          ),
          const VerticalDivider(width: 1, color: WoltColors.border),
          Expanded(
            child: isLoadingStores
                ? const Center(child: CircularProgressIndicator())
                : navIndex == 0
                    ? DarkStoresTab(
                        api: widget.api, stores: stores, onChanged: loadStores)
                    : navIndex == 1
                        ? WoltCatalogTab(
                            api: widget.api,
                            stores: stores,
                            selectedStoreId: selectedStoreId,
                            onSelectStore: (id) =>
                                setState(() => selectedStoreId = id),
                          )
                        : navIndex == 2
                            ? TeamTab(api: widget.api, stores: stores)
                            : navIndex == 3
                                ? OrdersLiveTab(api: widget.api, stores: stores)
                                : InsightsTab(api: widget.api, stores: stores),
          ),
        ],
      ),
    );
  }

  Widget buildNavButton(int index, IconData icon, String label) {
    final active = navIndex == index;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => navIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: active ? WoltColors.primaryLight : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: active ? WoltColors.primary : WoltColors.textSecondary,
                size: 22),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
                color: active ? WoltColors.primary : WoltColors.textMain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DarkStoresTab extends StatelessWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;
  final Future<void> Function() onChanged;

  const DarkStoresTab(
      {super.key,
      required this.api,
      required this.stores,
      required this.onChanged});

  void openStoreDialog(BuildContext context, {DarkStoreModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addressCtrl =
        TextEditingController(text: existing?.address ?? 'г. Мирный, ');
    final latCtrl =
        TextEditingController(text: (existing?.latitude ?? 62.5477).toString());
    final lonCtrl = TextEditingController(
        text: (existing?.longitude ?? 113.9809).toString());
    final radiusCtrl = TextEditingController(
        text: (existing?.deliveryRadiusM ?? 5000).toString());
    final openCtrl = TextEditingController(text: existing?.openTime ?? '08:00');
    final closeCtrl =
        TextEditingController(text: existing?.closeTime ?? '23:00');
    bool isActive = existing?.isActive ?? true;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
              existing == null ? 'Новый даркстор' : 'Редактировать даркстор',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                        labelText: 'Название точки',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: addressCtrl,
                    decoration: InputDecoration(
                        labelText: 'Адрес склада',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: latCtrl,
                            decoration: InputDecoration(
                                labelText: 'Широта (Lat)',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: TextField(
                            controller: lonCtrl,
                            decoration: InputDecoration(
                                labelText: 'Долгота (Lon)',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                    controller: radiusCtrl,
                    decoration: InputDecoration(
                        labelText: 'Радиус доставки (м)',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: openCtrl,
                        decoration: InputDecoration(
                          labelText: 'Открытие (ЧЧ:ММ)',
                          hintText: '08:00',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: closeCtrl,
                        decoration: InputDecoration(
                          labelText: 'Закрытие (ЧЧ:ММ)',
                          hintText: '23:00',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Прием заказов активен'),
                  activeThumbColor: WoltColors.primary,
                  value: isActive,
                  onChanged: (v) => setDialogState(() => isActive = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(ctx),
                child: const Text('Отмена')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        final lat = double.parse(latCtrl.text.trim());
                        final lon = double.parse(lonCtrl.text.trim());
                        final radius = int.parse(radiusCtrl.text.trim());
                        final openT = openCtrl.text.trim().isEmpty
                            ? '08:00'
                            : openCtrl.text.trim();
                        final closeT = closeCtrl.text.trim().isEmpty
                            ? '23:00'
                            : closeCtrl.text.trim();
                        if (existing == null) {
                          await api.createDarkStore(
                            name: nameCtrl.text.trim(),
                            address: addressCtrl.text.trim(),
                            latitude: lat,
                            longitude: lon,
                            radiusM: radius,
                            isActive: isActive,
                            openTime: openT,
                            closeTime: closeT,
                          );
                        } else {
                          await api.updateDarkStore(DarkStoreModel(
                            id: existing.id,
                            name: nameCtrl.text.trim(),
                            address: addressCtrl.text.trim(),
                            latitude: lat,
                            longitude: lon,
                            deliveryRadiusM: radius,
                            isActive: isActive,
                            openTime: openT,
                            closeTime: closeT,
                          ));
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        await onChanged();
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                      }
                    },
              child: Text(isSaving ? 'Сохранение...' : 'Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        title: const Text('Управление дарксторами',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: () => openStoreDialog(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Добавить даркстор'),
            ),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: stores.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final store = stores[index];
          return Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: WoltColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: WoltColors.border)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${store.name} (${store.isActive ? "Открыт" : "Закрыт"})',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                          '${store.address} • Радиус: ${store.deliveryRadiusM} м • Режим: ${store.openTime}–${store.closeTime}',
                          style:
                              const TextStyle(color: WoltColors.textSecondary)),
                    ],
                  ),
                ),
                Switch(
                  value: store.isActive,
                  activeThumbColor: WoltColors.primary,
                  onChanged: (v) async {
                    await api.updateDarkStore(DarkStoreModel(
                      id: store.id,
                      name: store.name,
                      address: store.address,
                      latitude: store.latitude,
                      longitude: store.longitude,
                      deliveryRadiusM: store.deliveryRadiusM,
                      isActive: v,
                      openTime: store.openTime,
                      closeTime: store.closeTime,
                    ));
                    await onChanged();
                  },
                ),
                IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => openStoreDialog(context, existing: store)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class WoltCatalogTab extends StatefulWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;
  final String? selectedStoreId;
  final ValueChanged<String> onSelectStore;

  const WoltCatalogTab({
    super.key,
    required this.api,
    required this.stores,
    required this.selectedStoreId,
    required this.onSelectStore,
  });

  @override
  State<WoltCatalogTab> createState() => WoltCatalogTabState();
}

class WoltCatalogTabState extends State<WoltCatalogTab> {
  List<AdminProductModel> products = [];
  bool isLoading = true;
  String searchQuery = '';
  String selectedCategory = 'Все';
  AdminProductModel? editingProduct;

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  @override
  void didUpdateWidget(covariant WoltCatalogTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedStoreId != widget.selectedStoreId) {
      editingProduct = null;
      loadProducts();
    }
  }

  Future<void> loadProducts() async {
    if (widget.selectedStoreId == null) return;
    setState(() => isLoading = true);
    try {
      final list = await widget.api.fetchProducts(widget.selectedStoreId!);
      setState(() {
        products = list;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  Future<void> toggleProductSnooze(AdminProductModel p, bool active) async {
    try {
      await widget.api.updateProduct(AdminProductModel(
        id: p.id,
        externalId: p.externalId,
        barcode: p.barcode,
        name: p.name,
        description: p.description,
        category: p.category,
        price: p.price,
        imageUrl: p.imageUrl,
        quantity: p.quantity,
        isActive: active,
      ));
      await loadProducts();
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              active
                  ? '«${p.name}» возвращен на витрину'
                  : '«${p.name}» поставлен на паузу (в стоп)',
            ),
            backgroundColor:
                active ? WoltColors.statusReadyText : WoltColors.textMain,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  int get zeroStockCount => products.where((p) => p.quantity == 0).length;
  int get hiddenCount => products.where((p) => !p.isActive).length;

  List<String> get categories {
    final set = <String>{
      'Все',
      'В стопе ($zeroStockCount)',
      'Скрытые ($hiddenCount)'
    };
    for (final p in products) {
      if (p.category.isNotEmpty) {
        set.add(p.category);
      }
    }
    return set.toList();
  }

  List<AdminProductModel> get filteredProducts {
    return products.where((p) {
      final matchesSearch = searchQuery.isEmpty ||
          p.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
          p.externalId.toLowerCase().contains(searchQuery.toLowerCase()) ||
          p.barcode.toLowerCase().contains(searchQuery.toLowerCase());

      if (!matchesSearch) return false;
      if (selectedCategory == 'Все') return true;
      if (selectedCategory.startsWith('В стопе')) return p.quantity == 0;
      if (selectedCategory.startsWith('Скрытые')) return !p.isActive;
      return p.category == selectedCategory;
    }).toList();
  }

  Future<void> saveInlineQty(AdminProductModel p, String rawValue) async {
    final parsed = int.tryParse(rawValue.trim());
    if (parsed == null || parsed < 0 || parsed == p.quantity) return;
    try {
      await widget.api.setInventory(widget.selectedStoreId!, p.id, parsed);
      setState(() => p.quantity = parsed);
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Остаток «${p.name}» обновлен: $parsed шт'),
            backgroundColor: WoltColors.statusReadyText,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void openNewProductDialog() {
    final extCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Продукты');
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '20');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Новая позиция в меню',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: extCtrl,
                  decoration: InputDecoration(
                      labelText: 'Артикул 1С (необязательно)',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
              const SizedBox(height: 12),
              TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                      labelText: 'Название товара',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
              const SizedBox(height: 12),
              TextField(
                  controller: catCtrl,
                  decoration: InputDecoration(
                      labelText: 'Категория',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: priceCtrl,
                          decoration: InputDecoration(
                              labelText: 'Цена (₽)',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12))))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: TextField(
                          controller: qtyCtrl,
                          decoration: InputDecoration(
                              labelText: 'Остаток (шт)',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12))))),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: WoltColors.primary,
                foregroundColor: Colors.white),
            onPressed: () async {
              if (widget.selectedStoreId == null ||
                  nameCtrl.text.trim().isEmpty) return;
              await widget.api.bulkSync(widget.selectedStoreId!, [
                {
                  'external_id': extCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'category': catCtrl.text.trim(),
                  'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                  'quantity': int.tryParse(qtyCtrl.text.trim()) ?? 0,
                }
              ]);
              if (ctx.mounted) Navigator.pop(ctx);
              await loadProducts();
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }

  void openBulkCsvDialog() {
    final csvCtrl = TextEditingController(
      text:
          '1C-201;Сыр Голландский 200г;Сыры;280;15\n1C-202;Яблоки Гала 1кг;Фрукты;190;30',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Массовый импорт (CSV / 1С)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Формат: Артикул_1С;Название;Категория;Цена;Остаток',
                  style:
                      TextStyle(fontSize: 13, color: WoltColors.textSecondary)),
              const SizedBox(height: 12),
              TextField(
                  controller: csvCtrl,
                  maxLines: 8,
                  decoration: InputDecoration(
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: WoltColors.primary,
                foregroundColor: Colors.white),
            onPressed: () async {
              if (widget.selectedStoreId == null) return;
              final items = <Map<String, dynamic>>[];
              for (final line in csvCtrl.text.split('\n')) {
                final parts = line.split(';');
                if (parts.length >= 4) {
                  items.add({
                    'external_id': parts[0].trim(),
                    'name': parts[1].trim(),
                    'category': parts[2].trim(),
                    'price':
                        double.tryParse(parts[3].trim().replaceAll(',', '.')) ??
                            0,
                    if (parts.length >= 5)
                      'quantity': int.tryParse(parts[4].trim()) ?? 0,
                  });
                }
              }
              if (items.isNotEmpty) {
                final count =
                    await widget.api.bulkSync(widget.selectedStoreId!, items);
                if (ctx.mounted) Navigator.pop(ctx);
                await loadProducts();
                if (mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Синхронизировано: $count')));
              }
            },
            child: const Text('Загрузить'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleList = filteredProducts;

    return Row(
      children: [
        Expanded(
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: WoltColors.surface,
              surfaceTintColor: Colors.transparent,
              title: Row(
                children: [
                  const Text('Склад:',
                      style: TextStyle(
                          fontSize: 16, color: WoltColors.textSecondary)),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: widget.selectedStoreId,
                    underline: const SizedBox(),
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: WoltColors.textMain),
                    items: widget.stores
                        .map((s) =>
                            DropdownMenuItem(value: s.id, child: Text(s.name)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) widget.onSelectStore(v);
                    },
                  ),
                ],
              ),
              actions: [
                OutlinedButton.icon(
                    onPressed: openBulkCsvDialog,
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Импорт CSV / 1С')),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: WoltColors.primary,
                        foregroundColor: Colors.white),
                    onPressed: openNewProductDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Добавить товар'),
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                Container(
                  color: WoltColors.surface,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        onChanged: (v) => setState(() => searchQuery = v),
                        decoration: InputDecoration(
                          hintText:
                              'Поиск по названию, штрихкоду или артикулу 1С...',
                          prefixIcon: const Icon(Icons.search,
                              color: WoltColors.textSecondary),
                          filled: true,
                          fillColor: WoltColors.background,
                          contentPadding: const EdgeInsets.symmetric(
                              vertical: 0, horizontal: 16),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: categories.map((cat) {
                            final selected = cat.startsWith('В стопе')
                                ? selectedCategory.startsWith('В стопе')
                                : cat.startsWith('Скрытые')
                                    ? selectedCategory.startsWith('Скрытые')
                                    : selectedCategory == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat),
                                selected: selected,
                                selectedColor: WoltColors.primary,
                                labelStyle: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : WoltColors.textMain,
                                    fontWeight: FontWeight.w600),
                                onSelected: (val) =>
                                    setState(() => selectedCategory = cat),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: WoltColors.border),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                  color: WoltColors.background,
                  child: const Row(
                    children: [
                      Expanded(
                          flex: 4,
                          child: Text('ТОВАР И КАТЕГОРИЯ',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textSecondary))),
                      Expanded(
                          flex: 2,
                          child: Text('ЦЕНА',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textSecondary))),
                      SizedBox(width: 68),
                      SizedBox(
                          width: 130,
                          child: Text('ОСТАТОК (ШТ)',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textSecondary))),
                      SizedBox(width: 40),
                    ],
                  ),
                ),
                Expanded(
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          itemCount: visibleList.length,
                          separatorBuilder: (ctx, idx) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final p = visibleList[index];
                            final isSelected = editingProduct?.id == p.id;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(() => editingProduct = p),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: isSelected
                                          ? WoltColors.primary
                                          : WoltColors.border,
                                      width: isSelected ? 2 : 1),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                                color: WoltColors.background,
                                                borderRadius:
                                                    BorderRadius.circular(10)),
                                            clipBehavior: Clip.antiAlias,
                                            child: p.imageUrl.isNotEmpty
                                                ? Image.network(p.imageUrl,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (c, e, s) =>
                                                        const Icon(
                                                            Icons
                                                                .fastfood_outlined,
                                                            color: WoltColors
                                                                .textSecondary))
                                                : const Icon(
                                                    Icons.fastfood_outlined,
                                                    color: WoltColors
                                                        .textSecondary),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        p.name,
                                                        style: TextStyle(
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: p.isActive
                                                              ? WoltColors
                                                                  .textMain
                                                              : WoltColors
                                                                  .textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                    if (!p.isActive) ...[
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 8,
                                                                vertical: 2),
                                                        decoration: BoxDecoration(
                                                            color: WoltColors
                                                                .statusOffBg,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        6)),
                                                        child: const Text(
                                                            'Скрыт',
                                                            style: TextStyle(
                                                                fontSize: 11,
                                                                color: WoltColors
                                                                    .statusOffText,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600)),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  '${p.category.isEmpty ? "Без категории" : p.category}${p.externalId.isNotEmpty ? " • 1С: ${p.externalId}" : ""}',
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      color: WoltColors
                                                          .textSecondary),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                          '${p.price.toStringAsFixed(0)} ₽',
                                          style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600)),
                                    ),
                                    Tooltip(
                                      message: p.isActive
                                          ? 'Активен на витрине (нажмите, чтобы скрыть)'
                                          : 'На паузе (нажмите, чтобы вернуть)',
                                      child: Switch(
                                        value: p.isActive,
                                        activeThumbColor: WoltColors.primary,
                                        onChanged: (val) =>
                                            toggleProductSnooze(p, val),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 130,
                                      child: InlineStockField(
                                        key: ValueKey('${p.id}-${p.quantity}'),
                                        initialQty: p.quantity,
                                        onSubmitted: (val) =>
                                            saveInlineQty(p, val),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.chevron_right,
                                          color: WoltColors.textSecondary),
                                      onPressed: () =>
                                          setState(() => editingProduct = p),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        if (editingProduct != null) ...[
          const VerticalDivider(width: 1, color: WoltColors.border),
          SizedBox(
            width: 380,
            child: ProductEditorDrawer(
              key: ValueKey(editingProduct!.id),
              product: editingProduct!,
              onClose: () => setState(() => editingProduct = null),
              onSave: (updated) async {
                await widget.api.updateProduct(updated);
                setState(() => editingProduct = null);
                await loadProducts();
              },
            ),
          ),
        ],
      ],
    );
  }
}

class InlineStockField extends StatefulWidget {
  final int initialQty;
  final ValueChanged<String> onSubmitted;
  const InlineStockField(
      {super.key, required this.initialQty, required this.onSubmitted});
  @override
  State<InlineStockField> createState() => InlineStockFieldState();
}

class InlineStockFieldState extends State<InlineStockField> {
  late final TextEditingController ctrl;
  late final FocusNode focusNode;
  @override
  void initState() {
    super.initState();
    ctrl = TextEditingController(text: widget.initialQty.toString());
    focusNode = FocusNode();
    focusNode.addListener(() {
      if (!focusNode.hasFocus) {
        widget.onSubmitted(ctrl.text);
      }
    });
  }

  @override
  void didUpdateWidget(covariant InlineStockField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQty != widget.initialQty) {
      ctrl.text = widget.initialQty.toString();
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isZero = widget.initialQty == 0;
    return SizedBox(
      height: 38,
      child: TextField(
        controller: ctrl,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 15,
          color: isZero ? WoltColors.statusOffText : WoltColors.textMain,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: isZero ? WoltColors.statusOffBg : WoltColors.background,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          suffixText: 'шт',
          suffixStyle:
              const TextStyle(fontSize: 12, color: WoltColors.textSecondary),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color:
                      isZero ? WoltColors.statusOffText : WoltColors.border)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color: isZero
                      ? WoltColors.statusOffText.withValues(alpha: 0.4)
                      : WoltColors.border)),
        ),
        onSubmitted: widget.onSubmitted,
      ),
    );
  }
}

class ProductEditorDrawer extends StatefulWidget {
  final AdminProductModel product;
  final VoidCallback onClose;
  final Future<void> Function(AdminProductModel) onSave;
  const ProductEditorDrawer(
      {super.key,
      required this.product,
      required this.onClose,
      required this.onSave});
  @override
  State<ProductEditorDrawer> createState() => ProductEditorDrawerState();
}

class ProductEditorDrawerState extends State<ProductEditorDrawer> {
  late final TextEditingController nameCtrl;
  late final TextEditingController descCtrl;
  late final TextEditingController catCtrl;
  late final TextEditingController priceCtrl;
  late final TextEditingController extCtrl;
  late final TextEditingController barcodeCtrl;
  late final TextEditingController imgCtrl;
  late bool isActive;
  bool isSaving = false;
  String? errorMessage;
  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.product.name);
    descCtrl = TextEditingController(text: widget.product.description);
    catCtrl = TextEditingController(text: widget.product.category);
    priceCtrl =
        TextEditingController(text: widget.product.price.toStringAsFixed(0));
    extCtrl = TextEditingController(text: widget.product.externalId);
    barcodeCtrl = TextEditingController(text: widget.product.barcode);
    imgCtrl = TextEditingController(text: widget.product.imageUrl);
    isActive = widget.product.isActive;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WoltColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Редактирование товара',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                IconButton(
                    icon: const Icon(Icons.close), onPressed: widget.onClose),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                        labelText: 'Название',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: catCtrl,
                    decoration: InputDecoration(
                        labelText: 'Категория',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: 'Цена (₽)',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                        labelText: 'Описание / вес',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: imgCtrl,
                    decoration: InputDecoration(
                        labelText: 'Ссылка на фото (URL)',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: extCtrl,
                            decoration: InputDecoration(
                                labelText: 'Артикул 1С',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: TextField(
                            controller: barcodeCtrl,
                            decoration: InputDecoration(
                                labelText: 'Штрихкод',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Показывать на витрине'),
                  activeThumbColor: WoltColors.primary,
                  value: isActive,
                  onChanged: (v) => setState(() => isActive = v),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: WoltColors.border))),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: WoltColors.statusOffBg,
                        borderRadius: BorderRadius.circular(10)),
                    child: Text(errorMessage!,
                        style: const TextStyle(
                            color: WoltColors.statusOffText,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: WoltColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    onPressed: isSaving
                        ? null
                        : () async {
                            setState(() {
                              isSaving = true;
                              errorMessage = null;
                            });
                            try {
                              await widget.onSave(AdminProductModel(
                                id: widget.product.id,
                                externalId: extCtrl.text.trim(),
                                barcode: barcodeCtrl.text.trim(),
                                name: nameCtrl.text.trim(),
                                description: descCtrl.text.trim(),
                                category: catCtrl.text.trim(),
                                price: double.tryParse(priceCtrl.text.trim()) ??
                                    widget.product.price,
                                imageUrl: imgCtrl.text.trim(),
                                quantity: widget.product.quantity,
                                isActive: isActive,
                              ));
                            } catch (e) {
                              setState(() {
                                isSaving = false;
                                errorMessage =
                                    e.toString().replaceAll('Exception: ', '');
                              });
                            }
                          },
                    child: Text(
                        isSaving ? 'Сохранение...' : 'Сохранить изменения',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TeamTab extends StatefulWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;

  const TeamTab({super.key, required this.api, required this.stores});

  @override
  State<TeamTab> createState() => TeamTabState();
}

class TeamTabState extends State<TeamTab> {
  List<AdminUserModel> users = [];
  bool isLoading = true;
  String roleFilter = 'all';

  @override
  void initState() {
    super.initState();
    loadUsers();
  }

  Future<void> loadUsers() async {
    setState(() => isLoading = true);
    try {
      final list = await widget.api.fetchUsers();
      setState(() {
        users = list;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  List<AdminUserModel> get filteredUsers {
    if (roleFilter == 'all') return users;
    return users.where((u) => u.role == roleFilter).toList();
  }

  String storeNameById(String? id) {
    if (id == null || id.isEmpty) return 'Не привязан к складу';
    for (final s in widget.stores) {
      if (s.id == id) return s.name;
    }
    return 'Склад не найден';
  }

  String roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Администратор';
      case 'picker':
        return 'Сборщик';
      case 'courier':
        return 'Курьер';
      default:
        return 'Клиент';
    }
  }

  String formatPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 &&
        (digits.startsWith('7') || digits.startsWith('8'))) {
      final p = digits.substring(1);
      return '+7 (${p.substring(0, 3)}) ${p.substring(3, 6)}-${p.substring(6, 8)}-${p.substring(8, 10)}';
    }
    return '+$digits';
  }

  void openStaffDialog({AdminUserModel? existing}) {
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '7');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    String selectedRole = (existing != null && existing.role != 'customer')
        ? existing.role
        : 'picker';
    String? selectedStoreId = existing?.homeDarkStoreId ??
        (widget.stores.isNotEmpty ? widget.stores.first.id : null);
    bool isActive = existing?.isActive ?? true;
    bool isSaving = false;
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            existing == null ? 'Новый сотрудник' : 'Редактировать доступ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: phoneCtrl,
                  readOnly: existing != null,
                  decoration: InputDecoration(
                    labelText: 'Телефон (например, 79991234567)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Имя сотрудника',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: InputDecoration(
                    labelText: 'Роль в системе',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'picker', child: Text('Сборщик (Picker)')),
                    DropdownMenuItem(
                        value: 'courier', child: Text('Курьер (Courier)')),
                    DropdownMenuItem(
                        value: 'admin', child: Text('Администратор (Admin)')),
                    DropdownMenuItem(
                        value: 'customer', child: Text('Клиент (Снять права)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedRole = v);
                  },
                ),
                if (selectedRole == 'picker' || selectedRole == 'courier') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue:
                        widget.stores.any((s) => s.id == selectedStoreId)
                            ? selectedStoreId
                            : null,
                    decoration: InputDecoration(
                      labelText: 'Домашний даркстор',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    items: widget.stores
                        .map((s) =>
                            DropdownMenuItem(value: s.id, child: Text(s.name)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => selectedStoreId = v),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Доступ к смене разрешен'),
                  activeThumbColor: WoltColors.primary,
                  value: isActive,
                  onChanged: (v) => setDialogState(() => isActive = v),
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMessage!,
                      style: const TextStyle(
                          color: WoltColors.statusOffText, fontSize: 13)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() {
                        isSaving = true;
                        errorMessage = null;
                      });
                      try {
                        await widget.api.upsertStaff(
                          phone: phoneCtrl.text.trim(),
                          name: nameCtrl.text.trim(),
                          role: selectedRole,
                          isActive: isActive,
                          homeDarkStoreId: (selectedRole == 'picker' ||
                                  selectedRole == 'courier')
                              ? selectedStoreId
                              : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await loadUsers();
                      } catch (e) {
                        setDialogState(() {
                          isSaving = false;
                          errorMessage =
                              e.toString().replaceAll('Exception: ', '');
                        });
                      }
                    },
              child: Text(isSaving ? 'Сохранение...' : 'Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = filteredUsers;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Команда и доступы',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh, color: WoltColors.primary),
              onPressed: loadUsers),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: () => openStaffDialog(),
              icon: const Icon(Icons.person_add_alt_1, size: 18),
              label: const Text('Добавить сотрудника'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: WoltColors.surface,
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
            child: Wrap(
              spacing: 8,
              children: [
                buildFilterChip('Все (${users.length})', 'all'),
                buildFilterChip('Сборщики', 'picker'),
                buildFilterChip('Курьеры', 'courier'),
                buildFilterChip('Администраторы', 'admin'),
                buildFilterChip('Клиенты', 'customer'),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    padding: const EdgeInsets.all(24),
                    itemCount: visible.length,
                    separatorBuilder: (ctx, idx) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final u = visible[index];
                      final isStaff = u.role != 'customer';
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: WoltColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: WoltColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: isStaff
                                    ? WoltColors.primaryLight
                                    : WoltColors.background,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                u.role == 'courier'
                                    ? Icons.delivery_dining_outlined
                                    : u.role == 'picker'
                                        ? Icons.shopping_bag_outlined
                                        : u.role == 'admin'
                                            ? Icons
                                                .admin_panel_settings_outlined
                                            : Icons.person_outline,
                                color: isStaff
                                    ? WoltColors.primary
                                    : WoltColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        u.name.isEmpty ? 'Без имени' : u.name,
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isStaff
                                              ? WoltColors.primaryLight
                                              : WoltColors.background,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          roleLabel(u.role),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isStaff
                                                ? WoltColors.primary
                                                : WoltColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${formatPhone(u.phone)}${u.role == 'picker' || u.role == 'courier' ? ' • ${storeNameById(u.homeDarkStoreId)}' : ''}',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color: WoltColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: u.isActive,
                              activeThumbColor: WoltColors.primary,
                              onChanged: (val) async {
                                await widget.api.upsertStaff(
                                  phone: u.phone,
                                  name: u.name,
                                  role: u.role,
                                  isActive: val,
                                  homeDarkStoreId: u.homeDarkStoreId,
                                );
                                await loadUsers();
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined,
                                  color: WoltColors.textSecondary),
                              onPressed: () => openStaffDialog(existing: u),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget buildFilterChip(String label, String value) {
    final selected = roleFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: WoltColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : WoltColors.textMain,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => roleFilter = value),
    );
  }
}

class OrdersLiveTab extends StatefulWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;

  const OrdersLiveTab({super.key, required this.api, required this.stores});

  @override
  State<OrdersLiveTab> createState() => OrdersLiveTabState();
}

class OrdersLiveTabState extends State<OrdersLiveTab> {
  List<AdminOrderModel> orders = [];
  List<AdminUserModel> allUsers = [];
  Map<String, String> userNames = {};
  Map<String, String> productNames = {};
  String storeFilter = 'all';
  String statusFilter = 'active';
  String searchQuery = '';
  int daysFilter = 0; // 0 - Всё время, 1 - Сегодня, 7 - 7 дней
  String sortOrder = 'newest'; // newest, oldest, amount_desc, amount_asc
  bool isLoading = true;
  AdminOrderModel? selectedOrder;
  Timer? pollTimer;
  bool autoRefresh = true;

  @override
  void initState() {
    super.initState();
    loadData();
    pollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (autoRefresh && mounted) {
        loadData(silent: true);
      }
    });
  }

  @override
  void dispose() {
    pollTimer?.cancel();
    super.dispose();
  }

  Future<void> loadData({bool silent = false}) async {
    if (!silent) {
      setState(() => isLoading = true);
    }
    try {
      final results = await Future.wait([
        widget.api.fetchOrders(),
        widget.api.fetchUsers(),
        widget.api.fetchPublicCatalogNames(),
      ]);

      final loadedOrders = results[0] as List<AdminOrderModel>;
      final loadedUsers = results[1] as List<AdminUserModel>;
      final loadedNames = results[2] as Map<String, String>;

      final uMap = <String, String>{};
      for (final u in loadedUsers) {
        uMap[u.id] =
            u.name.isNotEmpty ? '${u.name} (+${u.phone})' : '+${u.phone}';
      }

      // Подгружаем названия товаров со всех дарксторов
      for (final st in widget.stores) {
        try {
          final storeProducts = await widget.api.fetchProducts(st.id);
          for (final p in storeProducts) {
            loadedNames[p.id] = p.name;
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        orders = loadedOrders;
        allUsers = loadedUsers;
        userNames = uMap;
        productNames = loadedNames;
        if (selectedOrder != null) {
          final updated = loadedOrders.where((o) => o.id == selectedOrder!.id);
          selectedOrder = updated.isNotEmpty ? updated.first : null;
        }
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      if (!silent) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  void openReassignDialog(AdminOrderModel order) {
    final storePickers = allUsers
        .where((u) =>
            u.isActive &&
            u.role == 'picker' &&
            u.homeDarkStoreId == order.darkStoreId)
        .toList();
    final storeCouriers = allUsers
        .where((u) =>
            u.isActive &&
            u.role == 'courier' &&
            u.homeDarkStoreId == order.darkStoreId)
        .toList();

    String? selectedPicker =
        storePickers.any((u) => u.id == order.pickerId) ? order.pickerId : null;
    String? selectedCourier = storeCouriers.any((u) => u.id == order.courierId)
        ? order.courierId
        : null;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Исполнители заказа ${order.shortNumber}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedPicker,
                  isExpanded: true,
                  hint: Text(
                    storePickers.isEmpty
                        ? 'Нет сборщиков на складе (добавьте во вкладке Команда)'
                        : 'Выберите сборщика',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                  decoration: InputDecoration(
                    labelText: 'Сборщик (${storePickers.length} доступно)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: storePickers
                      .map((u) => DropdownMenuItem(
                            value: u.id,
                            child: Text(
                                '${u.name.isEmpty ? "Без имени" : u.name} (+${u.phone})'),
                          ))
                      .toList(),
                  onChanged: storePickers.isEmpty
                      ? null
                      : (v) => setDialogState(() => selectedPicker = v),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedCourier,
                  isExpanded: true,
                  hint: Text(
                    storeCouriers.isEmpty
                        ? 'Нет курьеров на складе (добавьте во вкладке Команда)'
                        : 'Выберите курьера',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                  decoration: InputDecoration(
                    labelText: 'Курьер (${storeCouriers.length} доступно)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: storeCouriers
                      .map((u) => DropdownMenuItem(
                            value: u.id,
                            child: Text(
                                '${u.name.isEmpty ? "Без имени" : u.name} (+${u.phone})'),
                          ))
                      .toList(),
                  onChanged: storeCouriers.isEmpty
                      ? null
                      : (v) => setDialogState(() => selectedCourier = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(ctx),
                child: const Text('Отмена')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed:
                  (isSaving || (storePickers.isEmpty && storeCouriers.isEmpty))
                      ? null
                      : () async {
                          setDialogState(() => isSaving = true);
                          try {
                            await widget.api.reassignOrderStaff(
                              orderId: order.id,
                              pickerId: selectedPicker,
                              courierId: selectedCourier,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            await loadData();
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text(e
                                        .toString()
                                        .replaceAll('Exception: ', ''))),
                              );
                            }
                          }
                        },
              child: Text(isSaving ? 'Сохранение...' : 'Назначить'),
            ),
          ],
        ),
      ),
    );
  }

  void openStatusDialog(AdminOrderModel order) {
    const statuses = [
      'confirmed',
      'assembling',
      'ready',
      'courier_assigned',
      'delivering',
      'delivered',
    ];
    String selected =
        statuses.contains(order.status) ? order.status : 'confirmed';
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Статус заказа ${order.shortNumber}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 380,
            child: DropdownButtonFormField<String>(
              initialValue: selected,
              decoration: InputDecoration(
                labelText: 'Новый статус заказа',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: statuses
                  .map((st) =>
                      DropdownMenuItem(value: st, child: Text(statusRu(st))))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setDialogState(() => selected = v);
                }
              },
            ),
          ),
          actions: [
            TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(ctx),
                child: const Text('Отмена')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: (isSaving || selected == order.status)
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        await widget.api.changeOrderStatus(order.id, selected);
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                        await loadData();
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text(e
                                    .toString()
                                    .replaceAll('Exception: ', ''))),
                          );
                        }
                      }
                    },
              child: Text(isSaving ? 'Сохранение...' : 'Применить'),
            ),
          ],
        ),
      ),
    );
  }

  List<AdminOrderModel> get filteredOrders {
    final now = DateTime.now();
    final q = searchQuery.trim().toLowerCase();

    final list = orders.where((o) {
      if (storeFilter != 'all' && o.darkStoreId != storeFilter) return false;

      if (statusFilter == 'active') {
        if (o.status == 'delivered' || o.status == 'cancelled') return false;
      } else if (statusFilter != 'all') {
        if (o.status != statusFilter) return false;
      }

      // Фильтр по периоду применяем в исторических вкладках
      if (statusFilter != 'active' && daysFilter > 0 && o.createdAt != null) {
        if (now.difference(o.createdAt!).inHours > daysFilter * 24) {
          return false;
        }
      }

      // Поиск по номеру DF-..., адресу или клиенту
      if (q.isNotEmpty) {
        final clientInfo = (userNames[o.userId] ?? o.userId).toLowerCase();
        final matchesNumber = o.shortNumber.toLowerCase().contains(q) ||
            o.id.toLowerCase().contains(q);
        final matchesAddress = o.address.toLowerCase().contains(q);
        final matchesClient = clientInfo.contains(q);
        if (!matchesNumber && !matchesAddress && !matchesClient) return false;
      }

      return true;
    }).toList();

    // В «Активных» автоматически поднимаем самые долгие по SLA наверх
    if (statusFilter == 'active') {
      list.sort((a, b) {
        final da = a.createdAt ?? now;
        final db = b.createdAt ?? now;
        return da.compareTo(db);
      });
    } else {
      list.sort((a, b) {
        switch (sortOrder) {
          case 'oldest':
            return (a.createdAt ?? now).compareTo(b.createdAt ?? now);
          case 'amount_desc':
            return b.totalAmount.compareTo(a.totalAmount);
          case 'amount_asc':
            return a.totalAmount.compareTo(b.totalAmount);
          case 'newest':
          default:
            return (b.createdAt ?? now).compareTo(a.createdAt ?? now);
        }
      });
    }

    return list;
  }

  String storeName(String id) {
    for (final s in widget.stores) {
      if (s.id == id) return s.name;
    }
    return 'Неизвестный склад';
  }

  String statusRu(String status) {
    switch (status) {
      case 'created':
        return 'Создан';
      case 'confirmed':
        return 'Новый (Подтвержден)';
      case 'assembling':
        return 'Собирается';
      case 'ready':
        return 'Готов к выдаче';
      case 'courier_assigned':
        return 'Назначен курьер';
      case 'delivering':
        return 'В пути к клиенту';
      case 'delivered':
        return 'Доставлен';
      case 'cancelled':
        return 'Отменен';
      default:
        return status;
    }
  }

  Color statusBg(String status) {
    if (status == 'cancelled') return WoltColors.statusOffBg;
    if (status == 'delivered' || status == 'ready')
      return WoltColors.statusReadyBg;
    return WoltColors.primaryLight;
  }

  Color statusFg(String status) {
    if (status == 'cancelled') return WoltColors.statusOffText;
    if (status == 'delivered' || status == 'ready')
      return WoltColors.statusReadyText;
    return WoltColors.primary;
  }

  bool canCancel(String status) {
    return status == 'created' ||
        status == 'confirmed' ||
        status == 'assembling' ||
        status == 'ready';
  }

  Future<void> confirmCancel(AdminOrderModel order) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Отменить заказ ${order.shortNumber}?'),
        content: const Text(
          'Заказ будет переведен в статус «Отменен», а все зарезервированные товары автоматически вернутся в свободный остаток на склад.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Нет')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: WoltColors.statusOffText,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Да, отменить заказ'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await widget.api.cancelOrder(order.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Заказ ${order.shortNumber} отменен, остатки возвращены на склад'),
            backgroundColor: WoltColors.statusReadyText,
          ),
        );
      }
      await loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = filteredOrders;

    return Row(
      children: [
        Expanded(
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: WoltColors.surface,
              surfaceTintColor: Colors.transparent,
              title: Row(
                children: [
                  const Text('Мониторинг заказов',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 16),
                  DropdownButton<String>(
                    value: storeFilter,
                    underline: const SizedBox(),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: WoltColors.primary),
                    items: [
                      const DropdownMenuItem(
                          value: 'all', child: Text('Все дарксторы')),
                      ...widget.stores.map((s) =>
                          DropdownMenuItem(value: s.id, child: Text(s.name))),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => storeFilter = v);
                    },
                  ),
                ],
              ),
              actions: [
                Row(
                  children: [
                    const Text('Авто 10с',
                        style: TextStyle(
                            fontSize: 13, color: WoltColors.textSecondary)),
                    const SizedBox(width: 4),
                    Switch(
                      value: autoRefresh,
                      activeThumbColor: WoltColors.primary,
                      onChanged: (v) => setState(() => autoRefresh = v),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, color: WoltColors.primary),
                  tooltip: 'Обновить заказы',
                  onPressed: () => loadData(),
                ),
                const SizedBox(width: 12),
              ],
            ),
            body: Column(
              children: [
                Container(
                  width: double.infinity,
                  color: WoltColors.surface,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          buildChip('Активные', 'active'),
                          buildChip('Все (${orders.length})', 'all'),
                          buildChip('Новые', 'confirmed'),
                          buildChip('В сборке', 'assembling'),
                          buildChip('Готовые', 'ready'),
                          buildChip('В пути', 'delivering'),
                          buildChip('Доставлены', 'delivered'),
                          buildChip('Отменены', 'cancelled'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 40,
                              child: TextField(
                                onChanged: (v) =>
                                    setState(() => searchQuery = v),
                                decoration: InputDecoration(
                                  hintText:
                                      'Поиск по номеру DF-..., адресу или телефону клиента...',
                                  prefixIcon: const Icon(Icons.search,
                                      size: 18,
                                      color: WoltColors.textSecondary),
                                  filled: true,
                                  fillColor: WoltColors.background,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (statusFilter == 'active') ...[
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(
                                color: WoltColors.primaryLight,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.sort,
                                      size: 16, color: WoltColors.primary),
                                  SizedBox(width: 6),
                                  Text(
                                    'Сортировка: по срочности (SLA)',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: WoltColors.primary),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            const SizedBox(width: 12),
                            Container(
                              height: 40,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: WoltColors.background,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  value: daysFilter,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: WoltColors.textMain),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 0, child: Text('За всё время')),
                                    DropdownMenuItem(
                                        value: 1,
                                        child: Text('За сегодня (24ч)')),
                                    DropdownMenuItem(
                                        value: 7, child: Text('За 7 дней')),
                                  ],
                                  onChanged: (v) {
                                    if (v != null)
                                      setState(() => daysFilter = v);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              height: 40,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: WoltColors.background,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: sortOrder,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: WoltColors.textMain),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'newest',
                                        child: Text('Сначала новые')),
                                    DropdownMenuItem(
                                        value: 'oldest',
                                        child: Text('Сначала старые')),
                                    DropdownMenuItem(
                                        value: 'amount_desc',
                                        child: Text('Дорогие сверху ↓')),
                                    DropdownMenuItem(
                                        value: 'amount_asc',
                                        child: Text('Дешёвые сверху ↑')),
                                  ],
                                  onChanged: (v) {
                                    if (v != null)
                                      setState(() => sortOrder = v);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: WoltColors.border),
                Expanded(
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : visible.isEmpty
                          ? const Center(
                              child: Text(
                                'Заказов по выбранному фильтру нет',
                                style: TextStyle(
                                    color: WoltColors.textSecondary,
                                    fontSize: 16),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(24),
                              itemCount: visible.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final o = visible[index];
                                final isSelected = selectedOrder?.id == o.id;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () =>
                                      setState(() => selectedOrder = o),
                                  child: Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      color: WoltColors.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isSelected
                                            ? WoltColors.primary
                                            : WoltColors.border,
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(o.shortNumber,
                                                style: const TextStyle(
                                                    fontSize: 17,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                            const SizedBox(width: 10),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: statusBg(o.status),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                statusRu(o.status),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: statusFg(o.status),
                                                ),
                                              ),
                                            ),
                                            slaBadge(o),
                                            const SizedBox(width: 10),
                                            Text(
                                              '• ${storeName(o.darkStoreId)}',
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  color:
                                                      WoltColors.textSecondary),
                                            ),
                                            const Spacer(),
                                            Text(
                                              '${o.totalAmount.toStringAsFixed(0)} ₽',
                                              style: const TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            if (o.status != 'delivered' &&
                                                o.status != 'cancelled') ...[
                                              const SizedBox(width: 10),
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    openStatusDialog(o),
                                                icon: const Icon(Icons.sync_alt,
                                                    size: 16),
                                                label: const Text('Статус'),
                                              ),
                                              const SizedBox(width: 10),
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    openReassignDialog(o),
                                                icon: const Icon(
                                                    Icons.person_pin_outlined,
                                                    size: 16),
                                                label:
                                                    const Text('Исполнители'),
                                              ),
                                            ],
                                            if (canCancel(o.status)) ...[
                                              const SizedBox(width: 10),
                                              OutlinedButton.icon(
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor:
                                                      WoltColors.statusOffText,
                                                  side: const BorderSide(
                                                      color: WoltColors
                                                          .statusOffText),
                                                ),
                                                onPressed: () =>
                                                    confirmCancel(o),
                                                icon: const Icon(
                                                    Icons.cancel_outlined,
                                                    size: 16),
                                                label: const Text('Отменить'),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'Адрес: ${o.address} • Клиент: ${userNames[o.userId] ?? o.userId}',
                                          style: const TextStyle(
                                              fontSize: 14,
                                              color: WoltColors.textMain),
                                        ),
                                        if (o.pickerId != null ||
                                            o.courierId != null) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            '${o.pickerId != null ? "Сборщик: ${userNames[o.pickerId!] ?? o.pickerId!}   " : ""}${o.courierId != null ? "Курьер: ${userNames[o.courierId!] ?? o.courierId!}" : ""}',
                                            style: const TextStyle(
                                                fontSize: 13,
                                                color:
                                                    WoltColors.textSecondary),
                                          ),
                                        ],
                                        if (o.items.isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            children: o.items.map((item) {
                                              final title = productNames[
                                                      item.productId] ??
                                                  'Товар';
                                              return Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: WoltColors.background,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '$title × ${item.quantity}',
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              }),
                ),
              ],
            ),
          ),
        ),
        if (selectedOrder != null) ...[
          const VerticalDivider(width: 1, color: WoltColors.border),
          SizedBox(
            width: 420,
            child: OrderDetailsDrawer(
              api: widget.api,
              order: selectedOrder!,
              storeName: storeName(selectedOrder!.darkStoreId),
              clientInfo:
                  userNames[selectedOrder!.userId] ?? selectedOrder!.userId,
              pickerInfo: selectedOrder!.pickerId != null
                  ? (userNames[selectedOrder!.pickerId!] ??
                      selectedOrder!.pickerId!)
                  : null,
              courierInfo: selectedOrder!.courierId != null
                  ? (userNames[selectedOrder!.courierId!] ??
                      selectedOrder!.courierId!)
                  : null,
              statusText: statusRu(selectedOrder!.status),
              statusBg: statusBg(selectedOrder!.status),
              statusFg: statusFg(selectedOrder!.status),
              onClose: () => setState(() => selectedOrder = null),
              onOpenStatus: () => openStatusDialog(selectedOrder!),
              onOpenReassign: () => openReassignDialog(selectedOrder!),
              onCancel: canCancel(selectedOrder!.status)
                  ? () => confirmCancel(selectedOrder!)
                  : null,
            ),
          ),
        ],
      ],
    );
  }

  Widget buildChip(String label, String value) {
    final selected = statusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: WoltColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : WoltColors.textMain,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => statusFilter = value),
    );
  }
}

Widget slaBadge(AdminOrderModel o) {
  if (o.createdAt == null ||
      o.status == 'delivered' ||
      o.status == 'cancelled') {
    return const SizedBox.shrink();
  }
  final mins = DateTime.now().difference(o.createdAt!).inMinutes;
  final isLate = mins >= 15;
  final isWarning = mins >= 8 && mins < 15;

  final bg = isLate
      ? WoltColors.statusOffBg
      : isWarning
          ? const Color(0xFFFFF4E5)
          : WoltColors.background;
  final fg = isLate
      ? WoltColors.statusOffText
      : isWarning
          ? const Color(0xFFB76E00)
          : WoltColors.textSecondary;

  return Container(
    margin: const EdgeInsets.only(left: 8),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration:
        BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.timer_outlined, size: 13, color: fg),
        const SizedBox(width: 4),
        Text(
          '$mins мин',
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
        ),
      ],
    ),
  );
}

class OrderDetailsDrawer extends StatefulWidget {
  final AdminApi api;
  final AdminOrderModel order;
  final String storeName;
  final String clientInfo;
  final String? pickerInfo;
  final String? courierInfo;
  final String statusText;
  final Color statusBg;
  final Color statusFg;
  final VoidCallback onClose;
  final VoidCallback onOpenStatus;
  final VoidCallback onOpenReassign;
  final VoidCallback? onCancel;

  const OrderDetailsDrawer({
    super.key,
    required this.api,
    required this.order,
    required this.storeName,
    required this.clientInfo,
    this.pickerInfo,
    this.courierInfo,
    required this.statusText,
    required this.statusBg,
    required this.statusFg,
    required this.onClose,
    required this.onOpenStatus,
    required this.onOpenReassign,
    this.onCancel,
  });

  @override
  State<OrderDetailsDrawer> createState() => OrderDetailsDrawerState();
}

class OrderDetailsDrawerState extends State<OrderDetailsDrawer> {
  OrderDetailsModel? details;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadDetails();
  }

  @override
  void didUpdateWidget(covariant OrderDetailsDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.id != widget.order.id ||
        oldWidget.order.status != widget.order.status) {
      loadDetails();
    }
  }

  Future<void> loadDetails() async {
    setState(() => isLoading = true);
    try {
      final res = await widget.api.fetchOrderDetails(widget.order.id);
      if (!mounted) return;
      setState(() {
        details = res;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  String eventLabel(String type) {
    switch (type) {
      case 'order.created':
        return 'Заказ создан клиентом';
      case 'order.confirmed':
        return 'Подтвержден и передан на склад';
      case 'order.picker_assigned':
        return 'Назначен сборщик';
      case 'order.assembling':
        return 'Сборка началась';
      case 'order.ready':
        return 'Заказ собран и готов к выдаче';
      case 'order.courier_assigned':
        return 'Назначен курьер';
      case 'order.staff_reassigned':
        return 'Исполнители изменены администратором';
      case 'order.delivering':
        return 'Курьер выехал к клиенту';
      case 'order.delivered':
        return 'Заказ вручен клиенту';
      case 'order.cancelled':
        return 'Заказ отменен';
      default:
        return type;
    }
  }

  String formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$d.$mo $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final isClosed = o.status == 'delivered' || o.status == 'cancelled';

    return Material(
      color: WoltColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Text(
                  'Заказ ${o.shortNumber}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.statusBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.statusText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: widget.statusFg,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                    icon: const Icon(Icons.close), onPressed: widget.onClose),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: WoltColors.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Даркстор: ${widget.storeName}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 6),
                            Text('Клиент: ${widget.clientInfo}',
                                style: const TextStyle(fontSize: 13)),
                            const SizedBox(height: 4),
                            Text('Адрес: ${o.address}',
                                style: const TextStyle(fontSize: 13)),
                            if (widget.pickerInfo != null) ...[
                              const SizedBox(height: 4),
                              Text('Сборщик: ${widget.pickerInfo}',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: WoltColors.textSecondary)),
                            ],
                            if (widget.courierInfo != null) ...[
                              const SizedBox(height: 4),
                              Text('Курьер: ${widget.courierInfo}',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: WoltColors.textSecondary)),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text('Состав заказа (чек)',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      if (details == null || details!.items.isEmpty)
                        const Text('Позиции не найдены',
                            style: TextStyle(color: WoltColors.textSecondary))
                      else
                        ...details!.items.map((item) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                border: Border.all(color: WoltColors.border),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: WoltColors.background,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: item.imageUrl.isNotEmpty
                                        ? Image.network(item.imageUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                                    Icons.fastfood_outlined,
                                                    size: 18))
                                        : const Icon(Icons.fastfood_outlined,
                                            size: 18),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(item.productName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13)),
                                        Text(
                                          '${item.unitPrice.toStringAsFixed(0)} ₽ × ${item.quantity} шт${item.externalId.isNotEmpty ? " • 1С: ${item.externalId}" : ""}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: WoltColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${item.totalPrice.toStringAsFixed(0)} ₽',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14),
                                  ),
                                ],
                              ),
                            )),
                      const Divider(height: 24, color: WoltColors.border),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Итого по заказу:',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                          Text('${o.totalAmount.toStringAsFixed(0)} ₽',
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.primary)),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Text('История заказа (Timeline)',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      if (details == null || details!.timeline.isEmpty)
                        const Text('Событий пока нет',
                            style: TextStyle(color: WoltColors.textSecondary))
                      else
                        ...details!.timeline.map((ev) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  const Icon(Icons.circle,
                                      size: 8, color: WoltColors.primary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(eventLabel(ev.eventType),
                                        style: const TextStyle(fontSize: 13)),
                                  ),
                                  Text(
                                    formatTime(ev.createdAt),
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: WoltColors.textSecondary),
                                  ),
                                ],
                              ),
                            )),
                    ],
                  ),
          ),
          if (!isClosed)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: WoltColors.border)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onOpenStatus,
                          icon: const Icon(Icons.sync_alt, size: 16),
                          label: const Text('Статус'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onOpenReassign,
                          icon: const Icon(Icons.person_pin_outlined, size: 16),
                          label: const Text('Исполнители'),
                        ),
                      ),
                    ],
                  ),
                  if (widget.onCancel != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: WoltColors.statusOffText,
                          side:
                              const BorderSide(color: WoltColors.statusOffText),
                        ),
                        onPressed: widget.onCancel,
                        icon: const Icon(Icons.cancel_outlined, size: 16),
                        label: const Text('Отменить заказ'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class InsightsTab extends StatefulWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;

  const InsightsTab({super.key, required this.api, required this.stores});

  @override
  State<InsightsTab> createState() => InsightsTabState();
}

class InsightsTabState extends State<InsightsTab> {
  InsightsModel? data;
  String storeFilter = '';
  int daysFilter = 0; // 0 - Всё время, 1 - Сегодня, 7 - 7 дней, 30 - 30 дней
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadInsights();
  }

  Future<void> loadInsights() async {
    setState(() => isLoading = true);
    try {
      final res = await widget.api.fetchInsights(
        darkStoreId: storeFilter,
        days: daysFilter,
      );
      setState(() {
        data = res;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            const Text('Аналитика и сводка',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(width: 16),
            DropdownButton<String>(
              value: storeFilter,
              underline: const SizedBox(),
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: WoltColors.primary),
              items: [
                const DropdownMenuItem(value: '', child: Text('Все дарксторы')),
                ...widget.stores.map(
                    (s) => DropdownMenuItem(value: s.id, child: Text(s.name))),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => storeFilter = v);
                  loadInsights();
                }
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: WoltColors.primary),
            onPressed: loadInsights,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: WoltColors.surface,
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
            child: Wrap(
              spacing: 8,
              children: [
                buildPeriodChip('За всё время', 0),
                buildPeriodChip('Сегодня (24ч)', 1),
                buildPeriodChip('7 дней', 7),
                buildPeriodChip('30 дней', 30),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: isLoading || data == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          buildKpiCard(
                            title: 'Выручка (доставлено)',
                            value:
                                '${data!.deliveredRevenue.toStringAsFixed(0)} ₽',
                            subtitle:
                                'В работе: +${data!.activeRevenue.toStringAsFixed(0)} ₽ (${data!.activeCount} зак.)',
                            icon: Icons.payments_outlined,
                            accent: WoltColors.statusReadyText,
                          ),
                          buildKpiCard(
                            title: 'Выполнено заказов',
                            value: '${data!.deliveredCount}',
                            subtitle: 'Активных сейчас: ${data!.activeCount}',
                            icon: Icons.check_circle_outline,
                            accent: WoltColors.primary,
                          ),
                          buildKpiCard(
                            title: 'Средний чек',
                            value: '${data!.averageCheck.toStringAsFixed(0)} ₽',
                            subtitle: 'По доставленным заказам',
                            icon: Icons.shopping_cart_checkout,
                            accent: WoltColors.primary,
                          ),
                          buildKpiCard(
                            title: 'Отмены',
                            value:
                                '${data!.cancelledCount} (${data!.cancelRatePct.toStringAsFixed(1)}%)',
                            subtitle:
                                'Сумма отмен: ${data!.cancelledAmount.toStringAsFixed(0)} ₽',
                            icon: Icons.cancel_outlined,
                            accent: WoltColors.statusOffText,
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: WoltColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: WoltColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Топ-5 продаваемых товаров',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 14),
                            if (data!.topProducts.isEmpty)
                              const Text(
                                'За выбранный период продаж еще не было',
                                style:
                                    TextStyle(color: WoltColors.textSecondary),
                              )
                            else
                              ...List.generate(data!.topProducts.length, (idx) {
                                final item = data!.topProducts[idx];
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: WoltColors.primaryLight,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '${idx + 1}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: WoltColors.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          item.name,
                                          style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      Text(
                                        '${item.quantity} шт',
                                        style: const TextStyle(
                                            color: WoltColors.textSecondary,
                                            fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(width: 20),
                                      SizedBox(
                                        width: 90,
                                        child: Text(
                                          '${item.revenue.toStringAsFixed(0)} ₽',
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget buildPeriodChip(String label, int days) {
    final selected = daysFilter == days;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: WoltColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : WoltColors.textMain,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) {
        setState(() => daysFilter = days);
        loadInsights();
      },
    );
  }

  Widget buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: WoltColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WoltColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 13,
                      color: WoltColors.textSecondary,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(value,
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(subtitle,
              style: const TextStyle(
                  fontSize: 12, color: WoltColors.textSecondary)),
        ],
      ),
    );
  }
}
