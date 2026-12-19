import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/services.dart';

void main() {
  runApp(const DailyFoodPickerApp());
}

class WoltColors {
  static const Color primary = Color(0xFF009DE0);
  static const Color primaryLight = Color(0xFFE5F6FD);
  static const Color background = Color(0xFFF6F7F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE4E7EB);
  static const Color textMain = Color(0xFF202125);
  static const Color textSecondary = Color(0xFF6E7179);
  static const Color statusNewBg = Color(0xFFFFF4E5);
  static const Color statusNewText = Color(0xFFB76E00);
  static const Color statusReadyBg = Color(0xFFE6F7ED);
  static const Color statusReadyText = Color(0xFF0F8A4B);
}

class PickerApi {
  // На ПК (Chrome) и при adb reverse на Android localhost:8080 работает одинаково
  static String get baseUrl => 'http://localhost:8080/api/v1';

  String? token;
  Map<String, String> productNames = {};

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
    token = data['access_token'];
    await loadCatalogNames();
  }

  Future<void> loadCatalogNames() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/catalog'));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        final List list = decoded is List
            ? decoded
            : (decoded['products'] ?? decoded['items'] ?? []);
        for (final p in list) {
          if (p['id'] != null && p['name'] != null) {
            productNames[p['id'].toString()] = p['name'].toString();
          }
        }
      }
    } catch (_) {}
  }

  Future<List<PickerOrder>> fetchOrders() async {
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
        .map((json) => PickerOrder.fromJson(json, productNames))
        .toList();
  }

  Future<void> takeOrderToAssemble(String orderId) async {
    // 1. Закрепляем заказ за сборщиком
    final assignRes = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/assign-picker'),
      headers: _headers,
    );
    if (assignRes.statusCode != 200) {
      throw Exception('Не удалось взять заказ: ${assignRes.body}');
    }
    // 2. Переводим статус в assembling
    final statusRes = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/status'),
      headers: _headers,
      body: jsonEncode({'status': 'assembling'}),
    );
    if (statusRes.statusCode != 200) {
      throw Exception('Не удалось сменить статус на сборку: ${statusRes.body}');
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

class OrderItemModel {
  final String productId;
  final String name;
  final int quantity;
  bool isPicked;

  OrderItemModel({
    required this.productId,
    required this.name,
    required this.quantity,
    this.isPicked = false,
  });
}

class PickerOrder {
  final String id;
  final String shortNumber;
  final String status; // confirmed, assembling, ready
  final String address;
  final double totalAmount;
  final List<OrderItemModel> items;

  PickerOrder({
    required this.id,
    required this.shortNumber,
    required this.status,
    required this.address,
    required this.totalAmount,
    required this.items,
  });

  factory PickerOrder.fromJson(
      Map<String, dynamic> json, Map<String, String> names) {
    final rawId = json['id']?.toString() ?? '';
    final shortId =
        rawId.length >= 6 ? 'DF-${rawId.substring(0, 6).toUpperCase()}' : rawId;
    final rawItems = (json['items'] as List?) ?? [];

    return PickerOrder(
      id: rawId,
      shortNumber: shortId,
      status: json['status']?.toString() ?? 'confirmed',
      address: (json['delivery_address']?.toString().isNotEmpty ?? false)
          ? json['delivery_address'].toString()
          : 'Адрес не указан',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      items: rawItems.map((i) {
        final pid = i['product_id']?.toString() ?? '';
        return OrderItemModel(
          productId: pid,
          name: names[pid] ??
              'Товар (${pid.length >= 6 ? pid.substring(0, 6) : pid})',
          quantity: (i['quantity'] as num?)?.toInt() ?? 1,
        );
      }).toList(),
    );
  }
}

class DailyFoodPickerApp extends StatelessWidget {
  const DailyFoodPickerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DailyFood Сборщик',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: WoltColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: WoltColors.primary),
        useMaterial3: true,
      ),
      home: const PickerLoginScreen(),
    );
  }
}

class PickerLoginScreen extends StatefulWidget {
  const PickerLoginScreen({super.key});

  @override
  State<PickerLoginScreen> createState() => PickerLoginScreenState();
}

class PickerLoginScreenState extends State<PickerLoginScreen> {
  final TextEditingController phoneCtrl =
      TextEditingController(text: '79990001122');
  final PickerApi api = PickerApi();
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
        MaterialPageRoute(builder: (_) => PickerDashboardScreen(api: api)),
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
          width: 380,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: WoltColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: WoltColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 16),
              const Text('Вход для сборщика',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Введите телефон сотрудника даркстора',
                  style: TextStyle(color: WoltColors.textSecondary)),
              const SizedBox(height: 20),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Телефон',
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
                      : const Text('Войти на смену',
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

class PickerDashboardScreen extends StatefulWidget {
  final PickerApi api;
  const PickerDashboardScreen({super.key, required this.api});

  @override
  State<PickerDashboardScreen> createState() => PickerDashboardScreenState();
}

class PickerDashboardScreenState extends State<PickerDashboardScreen> {
  String selectedTab = 'confirmed'; // confirmed, assembling, ready
  String? selectedOrderId;
  List<PickerOrder> allOrders = [];
  bool isLoading = true;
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

      // Сохраняем уже проставленные сборщиком галочки при фоновом обновлении
      final pickedMap = <String, Set<String>>{};
      for (final oldOrder in allOrders) {
        pickedMap[oldOrder.id] = oldOrder.items
            .where((i) => i.isPicked)
            .map((i) => i.productId)
            .toSet();
      }
      for (final newOrder in list) {
        final savedIds = pickedMap[newOrder.id];
        if (savedIds != null) {
          for (final item in newOrder.items) {
            if (savedIds.contains(item.productId)) {
              item.isPicked = true;
            }
          }
        }
      }

      // Виброотклик, если прилетел новый заказ в статусе confirmed
      final oldNewCount = allOrders
          .where((o) => o.status == 'confirmed' || o.status == 'created')
          .length;
      final incomingNewCount = list
          .where((o) => o.status == 'confirmed' || o.status == 'created')
          .length;
      if (silent && incomingNewCount > oldNewCount) {
        const MethodChannel('dailyfood/alerts').invokeMethod('newOrderAlert');
        if (mounted) {
          // ваш SnackBar с баннером
        }
      }

      if (!mounted) return;
      setState(() {
        allOrders = list;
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

  List<PickerOrder> get filteredOrders {
    if (selectedTab == 'confirmed') {
      return allOrders
          .where((o) => o.status == 'confirmed' || o.status == 'created')
          .toList();
    }
    return allOrders.where((o) => o.status == selectedTab).toList();
  }

  PickerOrder? get currentOrder {
    if (filteredOrders.isEmpty) return null;
    try {
      return filteredOrders.firstWhere((o) => o.id == selectedOrderId);
    } catch (_) {
      return filteredOrders.first;
    }
  }

  Future<void> handleAdvanceStatus(PickerOrder order) async {
    setState(() => isActionLoading = true);
    try {
      if (order.status == 'confirmed' || order.status == 'created') {
        await widget.api.takeOrderToAssemble(order.id);
        selectedTab = 'assembling';
        selectedOrderId = order.id;
      } else if (order.status == 'assembling') {
        await widget.api.markOrderReady(order.id);
        selectedTab = 'ready';
        selectedOrderId = order.id;
      }
      await loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => isActionLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 800;
        return Scaffold(
          appBar: buildAppBar(),
          body: isLoading
              ? const Center(child: CircularProgressIndicator())
              : (isDesktop ? buildDesktopLayout() : buildMobileLayout()),
        );
      },
    );
  }

  PreferredSizeWidget buildAppBar() {
    int countNew = allOrders
        .where((o) => o.status == 'confirmed' || o.status == 'created')
        .length;
    int countPicking = allOrders.where((o) => o.status == 'assembling').length;
    int countReady = allOrders.where((o) => o.status == 'ready').length;

    return AppBar(
      backgroundColor: WoltColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                color: WoltColors.primary,
                borderRadius: BorderRadius.circular(8)),
            child: const Text('DailyFood',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
          ),
          const SizedBox(width: 10),
          const Text('Сборка • Живая база',
              style: TextStyle(
                  color: WoltColors.textMain,
                  fontSize: 16,
                  fontWeight: FontWeight.w600)),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh, color: WoltColors.primary),
          tooltip: 'Обновить заказы',
          onPressed: loadOrders,
        ),
        const SizedBox(width: 8),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(54),
        child: Container(
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: WoltColors.border))),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              buildTabChip('Новые ($countNew)', 'confirmed'),
              const SizedBox(width: 8),
              buildTabChip('В работе ($countPicking)', 'assembling'),
              const SizedBox(width: 8),
              buildTabChip('Готовые ($countReady)', 'ready'),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildTabChip(String label, String status) {
    final bool isSelected = selectedTab == status;
    return GestureDetector(
      onTap: () => setState(() {
        selectedTab = status;
        selectedOrderId = null;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? WoltColors.primary : WoltColors.background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: isSelected ? Colors.white : WoltColors.textMain,
              fontWeight: FontWeight.w600,
              fontSize: 14),
        ),
      ),
    );
  }

  Widget buildDesktopLayout() {
    final orders = filteredOrders;
    final activeOrder = currentOrder;
    if (orders.isEmpty) {
      return const Center(
          child: Text('В этой вкладке пока нет заказов',
              style: TextStyle(color: WoltColors.textSecondary, fontSize: 16)));
    }
    return Row(
      children: [
        SizedBox(
          width: 380,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = orders[index];
              return OrderCard(
                order: order,
                isSelected: activeOrder?.id == order.id,
                onTap: () => setState(() => selectedOrderId = order.id),
              );
            },
          ),
        ),
        const VerticalDivider(width: 1, color: WoltColors.border),
        Expanded(
          child: activeOrder == null
              ? const SizedBox()
              : OrderDetailPane(
                  order: activeOrder,
                  isBusy: isActionLoading,
                  onToggleItem: (item) =>
                      setState(() => item.isPicked = !item.isPicked),
                  onAdvanceStatus: () => handleAdvanceStatus(activeOrder),
                ),
        ),
      ],
    );
  }

  Widget buildMobileLayout() {
    final orders = filteredOrders;
    if (orders.isEmpty) {
      return const Center(
          child: Text('В этой вкладке пока нет заказов',
              style: TextStyle(color: WoltColors.textSecondary, fontSize: 16)));
    }
    return RefreshIndicator(
      onRefresh: loadOrders,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final order = orders[index];
          return OrderCard(
            order: order,
            isSelected: false,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: Text('Заказ ${order.shortNumber}')),
                    body: StatefulBuilder(
                      builder: (ctx, setModalState) {
                        return OrderDetailPane(
                          order: order,
                          isBusy: isActionLoading,
                          onToggleItem: (item) {
                            setState(() => item.isPicked = !item.isPicked);
                            setModalState(() {});
                          },
                          onAdvanceStatus: () async {
                            await handleAdvanceStatus(order);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  final PickerOrder order;
  final bool isSelected;
  final VoidCallback onTap;

  const OrderCard(
      {super.key,
      required this.order,
      required this.isSelected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final totalItems = order.items.fold<int>(0, (sum, i) => sum + i.quantity);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: WoltColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isSelected ? WoltColors.primary : WoltColors.border,
              width: isSelected ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(order.shortNumber,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: order.status == 'ready'
                        ? WoltColors.statusReadyBg
                        : WoltColors.statusNewBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${order.totalAmount.toStringAsFixed(0)} ₽',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: order.status == 'ready'
                          ? WoltColors.statusReadyText
                          : WoltColors.statusNewText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(order.address,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 10),
            Text('$totalItems шт. • Статус: ${order.status}',
                style: const TextStyle(
                    fontSize: 13, color: WoltColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class OrderDetailPane extends StatelessWidget {
  final PickerOrder order;
  final bool isBusy;
  final Function(OrderItemModel) onToggleItem;
  final VoidCallback onAdvanceStatus;

  const OrderDetailPane({
    super.key,
    required this.order,
    required this.isBusy,
    required this.onToggleItem,
    required this.onAdvanceStatus,
  });

  @override
  Widget build(BuildContext context) {
    final bool allPicked =
        order.items.isEmpty || order.items.every((item) => item.isPicked);
    final bool isPicking = order.status == 'assembling';
    final bool isIncoming =
        order.status == 'confirmed' || order.status == 'created';

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: WoltColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: WoltColors.border)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Заказ ${order.shortNumber}',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 18, color: WoltColors.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                            child: Text(order.address,
                                style: const TextStyle(fontSize: 15))),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text('Состав заказа',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (order.items.isEmpty)
                const Text('Список позиций пуст',
                    style: TextStyle(color: WoltColors.textSecondary)),
              ...order.items.map((item) => GestureDetector(
                    onTap: isPicking ? () => onToggleItem(item) : null,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: item.isPicked
                            ? WoltColors.background
                            : WoltColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: WoltColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: item.isPicked
                                  ? WoltColors.border
                                  : WoltColors.primaryLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('${item.quantity}x',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: item.isPicked
                                        ? WoltColors.textSecondary
                                        : WoltColors.primary)),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: item.isPicked
                                    ? WoltColors.textSecondary
                                    : WoltColors.textMain,
                                decoration: item.isPicked
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          if (isPicking)
                            Checkbox(
                              value: item.isPicked,
                              activeColor: WoltColors.primary,
                              onChanged: (_) => onToggleItem(item),
                            ),
                        ],
                      ),
                    ),
                  )),
            ],
          ),
        ),
        if (order.status != 'ready')
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
                color: WoltColors.surface,
                border: Border(top: BorderSide(color: WoltColors.border))),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: (isIncoming || allPicked)
                      ? WoltColors.primary
                      : WoltColors.border,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: (!isBusy && (isIncoming || allPicked))
                    ? onAdvanceStatus
                    : null,
                child: isBusy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : Text(
                        isIncoming
                            ? 'Взять заказ в сборку'
                            : allPicked
                                ? 'Завершить сборку • Готово к выдаче'
                                : 'Отметьте все товары для завершения',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
