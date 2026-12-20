import 'package:flutter/material.dart';
import 'dart:async';

//refactoring
import 'core/theme/wolt_colors.dart';
import 'admin/models/admin_models.dart';
import 'admin/services/admin_api.dart';
import 'admin/screens/dark_stores_tab.dart';
import 'admin/screens/team_tab.dart';
import 'admin/screens/insights_tab.dart';
import 'admin/screens/catalog_tab.dart';

void main() {
  runApp(const DailyFoodAdminApp());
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
