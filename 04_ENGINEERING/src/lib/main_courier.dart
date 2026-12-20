import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'courier/screens/courier_profile_screen.dart';

void main() {
  runApp(const DailyFoodCourierApp());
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
  static const Color statusRouteBg = Color(0xFFFFF4E5);
  static const Color statusRouteText = Color(0xFFB76E00);
}

class CourierApi {
  static const String baseUrl = 'http://localhost:8080/api/v1';
  String? token;
  String courierName = '';
  String courierPhone = '';
  Map<String, String> productNamesCache = {};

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
    if (role != 'courier') {
      throw Exception('У пользователя роль "$role", требуется "courier"');
    }
    token = data['access_token'];
    courierName = data['user']?['name']?.toString() ?? 'Курьер';
    courierPhone = phone;

    await _loadCatalogNames();
  }

  Future<void> _loadCatalogNames() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/catalog?lat=62.5477&lon=113.9809'),
      );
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
          'Ошибка загрузки заказов (${res.statusCode}): ${res.body}');
    }
    final List list = jsonDecode(utf8.decode(res.bodyBytes)) ?? [];
    return list
        .map((e) => CourierOrder.fromJson(e, productNamesCache))
        .toList();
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
          'Не удалось загрузить историю заказа (${res.statusCode})');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }
}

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
      Map<String, dynamic> json, Map<String, String> namesCache) {
    final rawId = json['id']?.toString() ?? '';
    final shortId =
        rawId.length >= 6 ? 'DF-${rawId.substring(0, 6).toUpperCase()}' : rawId;
    final rawItems = (json['items'] as List?) ?? [];

    return CourierOrder(
      id: rawId,
      shortNumber: shortId,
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

class DailyFoodCourierApp extends StatelessWidget {
  const DailyFoodCourierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DailyFood Courier',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: WoltColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: WoltColors.primary),
        useMaterial3: true,
      ),
      home: const CourierLoginScreen(),
    );
  }
}

class CourierLoginScreen extends StatefulWidget {
  const CourierLoginScreen({super.key});

  @override
  State<CourierLoginScreen> createState() => CourierLoginScreenState();
}

class CourierLoginScreenState extends State<CourierLoginScreen> {
  final TextEditingController phoneCtrl = TextEditingController(text: '7');
  final CourierApi api = CourierApi();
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
        MaterialPageRoute(builder: (_) => CourierDashboardScreen(api: api)),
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
          margin: const EdgeInsets.all(20),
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
                  const Text('Courier Partner',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: WoltColors.textSecondary)),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Выход на линию',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('Введите телефон курьера, привязанного к даркстору',
                  style: TextStyle(color: WoltColors.textSecondary)),
              const SizedBox(height: 20),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Номер телефона (7999...)',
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
                      : const Text('Начать смену',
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

class CourierDashboardScreen extends StatefulWidget {
  final CourierApi api;
  const CourierDashboardScreen({super.key, required this.api});

  @override
  State<CourierDashboardScreen> createState() => CourierDashboardScreenState();
}

class CourierDashboardScreenState extends State<CourierDashboardScreen> {
  String selectedTab = 'available'; // available (isUnassignedReady), active
  List<CourierOrder> allOrders = [];
  Set<String> knownOrderIds = {};
  bool isLoading = true;
  int navIndex = 0; // 0 - Доставки, 1 - Профиль
  bool isActionLoading = false;
  Timer? pollTimer;

  @override
  void initState() {
    super.initState();
    loadOrders();
    pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && !isActionLoading) {
        loadOrders(silent: true);
      }
    });
  }

  @override
  void dispose() {
    pollTimer?.cancel();
    super.dispose();
  }

  Future<void> loadOrders({bool silent = false}) async {
    if (!silent) {
      setState(() => isLoading = true);
    }
    try {
      final list = await widget.api.fetchOrders();

      final incomingIds = list
          .where((o) => o.status == 'ready' || o.status == 'courier_assigned')
          .map((o) => o.id)
          .toSet();

      final hasNewIncoming = knownOrderIds.isNotEmpty &&
          incomingIds.any((id) => !knownOrderIds.contains(id));
      knownOrderIds = incomingIds;

      if (!mounted) return;
      setState(() {
        allOrders = list;
        isLoading = false;
        if (!silent &&
            selectedTab == 'available' &&
            !list.any((o) => o.isUnassignedReady) &&
            list.any((o) => o.status != 'delivered' && !o.isUnassignedReady)) {
          selectedTab = 'active';
        }
      });

      if (hasNewIncoming) {
        const MethodChannel('dailyfood/alerts').invokeMethod('newOrderAlert');
        if (mounted) {
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(Icons.delivery_dining, color: Colors.white),
                  SizedBox(width: 10),
                  Text(
                    'Новый заказ готов к доставке!',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              backgroundColor: WoltColors.primary,
              duration: const Duration(seconds: 4),
              action: SnackBarAction(
                label: 'Открыть',
                textColor: Colors.white,
                onPressed: () => setState(() {
                  navIndex = 0;
                  selectedTab = 'available';
                }),
              ),
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        allOrders = list;
        if (!silent &&
            list.any((o) => o.status != 'delivered' && !o.isUnassignedReady)) {
          selectedTab = 'active';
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

  List<CourierOrder> get visibleOrders {
    if (selectedTab == 'available') {
      return allOrders.where((o) => o.isUnassignedReady).toList();
    }
    return allOrders
        .where((o) => o.status != 'delivered' && !o.isUnassignedReady)
        .toList();
  }

  Future<void> handleNextStep(CourierOrder order) async {
    setState(() => isActionLoading = true);
    try {
      if (order.status == 'ready') {
        if (order.courierId == null || order.courierId!.isEmpty) {
          await widget.api.assignOrder(order.id);
        }
        await widget.api.setOrderStatus(order.id, 'courier_assigned');
        selectedTab = 'active';
      } else if (order.status == 'courier_assigned') {
        await widget.api.setOrderStatus(order.id, 'delivering');
      } else if (order.status == 'delivering') {
        await widget.api.setOrderStatus(order.id, 'delivered');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Заказ ${order.shortNumber} успешно вручен!'),
              backgroundColor: WoltColors.statusReadyText,
            ),
          );
        }
      }
      await loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => isActionLoading = false);
    }
  }

  void copyAddress(String address) {
    Clipboard.setData(ClipboardData(text: address));
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Адрес скопирован: $address'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  //--------------------------------------------------------
  // Звонок пользователю

  Future<void> callCustomer(String phone) async {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Телефон клиента не указан')),
      );
      return;
    }
    await const MethodChannel('dailyfood/alerts')
        .invokeMethod('openDialer', {'phone': clean});
  }

  // Вызов навигатора

  Future<void> openNavigator(CourierOrder order) async {
    await const MethodChannel('dailyfood/alerts').invokeMethod('openMaps', {
      'lat': order.latitude,
      'lon': order.longitude,
      'address': order.address,
    });
  }

  //--------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final availableCount = allOrders.where((o) => o.isUnassignedReady).length;
    final activeCount = allOrders
        .where((o) => o.status != 'delivered' && !o.isUnassignedReady)
        .length;
    final deliveredOrders =
        allOrders.where((o) => o.status == 'delivered').toList();
    final deliveredSum =
        deliveredOrders.fold<double>(0.0, (sum, o) => sum + o.totalAmount);
    final orders = visibleOrders;

    final Widget deliveriesBody = Scaffold(
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: WoltColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'DailyFood',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Курьер: ${widget.api.courierName}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: WoltColors.textMain,
                    fontSize: 16,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: WoltColors.primary),
            tooltip: 'Обновить',
            onPressed: () => loadOrders(),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: WoltColors.border)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                buildTabChip('На полке ($availableCount)', 'available'),
                const SizedBox(width: 10),
                buildTabChip('Мои в доставке ($activeCount)', 'active'),
              ],
            ),
          ),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : orders.isEmpty
              ? RefreshIndicator(
                  onRefresh: () => loadOrders(),
                  child: ListView(
                    children: [
                      SizedBox(
                          height: MediaQuery.of(context).size.height * 0.32),
                      Center(
                        child: Text(
                          selectedTab == 'available'
                              ? 'Готовых заказов на складе пока нет'
                              : 'У вас нет активных доставок',
                          style: const TextStyle(
                              color: WoltColors.textSecondary, fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => loadOrders(),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) =>
                        buildOrderCard(orders[index]),
                  ),
                ),
    );

    return Scaffold(
      body: navIndex == 0
          ? deliveriesBody
          : CourierProfileScreen(
              courierName: widget.api.courierName,
              courierPhone: widget.api.courierPhone,
              deliveredTodayCount: deliveredOrders.length,
              deliveredTodaySum: deliveredSum,
              onFetchDetails: widget.api.fetchOrderDetails,
              completedOrders: deliveredOrders.map((o) {
                final timeStr = o.createdAt != null
                    ? '${o.createdAt!.day.toString().padLeft(2, '0')}.${o.createdAt!.month.toString().padLeft(2, '0')}.${o.createdAt!.year} в ${o.createdAt!.hour.toString().padLeft(2, '0')}:${o.createdAt!.minute.toString().padLeft(2, '0')}'
                    : '';

                return {
                  'id': o.id,
                  'shortNumber': o.shortNumber,
                  'address': o.address,
                  'comment': o.deliveryComment,
                  'time': timeStr,
                  'amount': o.totalAmount,
                };
              }).toList(),
              onLogout: () {
                pollTimer?.cancel();
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const CourierLoginScreen()),
                );
              },
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: navIndex,
        backgroundColor: WoltColors.surface,
        indicatorColor: WoltColors.primaryLight,
        onDestinationSelected: (idx) => setState(() => navIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.delivery_dining_outlined),
            selectedIcon:
                Icon(Icons.delivery_dining, color: WoltColors.primary),
            label: 'Доставки',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: WoltColors.primary),
            label: 'Профиль',
          ),
        ],
      ),
    );
  }

  Widget buildOrderCard(CourierOrder order) {
    final isReady = order.status == 'ready';
    final isAssigned = order.status == 'courier_assigned';
    final mins = order.createdAt != null
        ? DateTime.now().difference(order.createdAt!).inMinutes
        : null;

    final statusLabel = isReady
        ? 'Заберите пакет у сборщика'
        : isAssigned
            ? 'Пакет назначен на вас'
            : 'В пути к клиенту';

    final actionLabel = isReady
        ? 'Взять заказ'
        : isAssigned
            ? 'Забрал пакет, выезжаю'
            : 'Заказ вручен клиенту';

    final actionColor = isReady
        ? WoltColors.primary
        : isAssigned
            ? const Color(0xFFB76E00)
            : WoltColors.statusReadyText;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: WoltColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WoltColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                order.shortNumber,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isReady
                      ? WoltColors.statusReadyBg
                      : WoltColors.statusRouteBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isReady
                        ? WoltColors.statusReadyText
                        : WoltColors.statusRouteText,
                  ),
                ),
              ),
              const Spacer(),
              if (mins != null)
                Text(
                  '$mins мин',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: mins >= 15 ? Colors.red : WoltColors.textSecondary,
                  ),
                ),
            ],
          ),
          if (order.createdAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'Оформлен: ${order.createdAt!.day.toString().padLeft(2, '0')}.${order.createdAt!.month.toString().padLeft(2, '0')}.${order.createdAt!.year} в ${order.createdAt!.hour.toString().padLeft(2, '0')}:${order.createdAt!.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(
                fontSize: 12,
                color: WoltColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 14),
          InkWell(
            onTap: () => copyAddress(order.address),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WoltColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      color: WoltColors.primary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.address,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Нажмите, чтобы скопировать адрес',
                          style: TextStyle(
                              fontSize: 12, color: WoltColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.copy,
                      size: 18, color: WoltColors.textSecondary),
                ],
              ),
            ),
          ),
          if (order.deliveryComment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: WoltColors.statusRouteBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: WoltColors.statusRouteText.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline,
                      size: 18, color: WoltColors.statusRouteText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.deliveryComment,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: WoltColors.textMain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: WoltColors.primary),
                    foregroundColor: WoltColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => callCustomer(order.customerPhone),
                  icon: const Icon(Icons.phone_outlined, size: 18),
                  label: Text(
                    order.customerName.isNotEmpty
                        ? 'Позвонить (${order.customerName})'
                        : 'Позвонить клиенту',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: WoltColors.primary),
                    foregroundColor: WoltColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => openNavigator(order),
                  icon: const Icon(Icons.navigation_outlined, size: 18),
                  label: const Text('Навигатор'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Состав пакета (${order.items.fold(0, (s, i) => s + i.quantity)} поз. • ${order.totalAmount.toStringAsFixed(0)} ₽):',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: WoltColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: order.items.map((item) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: WoltColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${item.name} × ${item.quantity}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: WoltColors.primary,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: actionColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: isActionLoading ? null : () => handleNextStep(order),
              child: Text(
                isActionLoading ? 'Обработка...' : actionLabel,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildTabChip(String label, String tab) {
    final selected = selectedTab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedTab = tab),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? WoltColors.primary : WoltColors.background,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : WoltColors.textMain,
            ),
          ),
        ),
      ),
    );
  }
} // <--- класс CourierDashboardScreenState закрывается здесь!
