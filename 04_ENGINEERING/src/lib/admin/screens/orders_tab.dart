import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'order_details_drawer.dart';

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
  AdminOrderModel? selectedOrder;
  bool isLoading = true;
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

    showDialog<bool>(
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
    const nextMap = <String, List<String>>{
      'created': ['confirmed'],
      'confirmed': ['assembling'],
      'assembling': ['ready'],
      'ready': ['courier_assigned'],
      'courier_assigned': ['delivering'],
      'delivering': ['delivered'],
    };
    final allowed = nextMap[order.status] ?? [];
    if (allowed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Для этого статуса нет доступных переходов')),
      );
      return;
    }

    String selected = allowed.first;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Следующий этап заказа ${order.shortNumber}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Текущий статус: ${statusRu(order.status)}',
                  style: const TextStyle(
                      fontSize: 13, color: WoltColors.textSecondary),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  decoration: InputDecoration(
                    labelText: 'Перевести в статус',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: allowed
                      .map((st) => DropdownMenuItem(
                          value: st, child: Text(statusRu(st))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() => selected = v);
                    }
                  },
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
              child: Text(isSaving ? 'Сохранение...' : 'Подтвердить'),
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
      if (statusFilter != 'active' && daysFilter > 0 && o.createdAt != null) {
        if (now.difference(o.createdAt!).inHours > daysFilter * 24) {
          return false;
        }
      }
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
    if (status == 'delivered' || status == 'ready') {
      return WoltColors.statusReadyBg;
    }
    return WoltColors.primaryLight;
  }

  Color statusFg(String status) {
    if (status == 'cancelled') return WoltColors.statusOffText;
    if (status == 'delivered' || status == 'ready') {
      return WoltColors.statusReadyText;
    }
    return WoltColors.primary;
  }

  bool canCancel(String status) {
    return status == 'created' ||
        status == 'confirmed' ||
        status == 'assembling' ||
        status == 'ready';
  }

  Future<void> confirmCancel(AdminOrderModel order) async {
    final ok = await showDialog(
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
                                    if (v != null) {
                                      setState(() => daysFilter = v);
                                    }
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
                                    if (v != null) {
                                      setState(() => sortOrder = v);
                                    }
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
                                            Expanded(
                                              child: Text(
                                                '• ${storeName(o.darkStoreId)}',
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 13,
                                                    color: WoltColors
                                                        .textSecondary),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              '${o.totalAmount.toStringAsFixed(0)} ₽',
                                              style: const TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            if (selectedOrder == null &&
                                                o.status != 'delivered' &&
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
                                            if (selectedOrder == null &&
                                                canCancel(o.status)) ...[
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
                              },
                            ),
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
