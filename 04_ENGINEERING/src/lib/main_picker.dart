import 'package:flutter/material.dart';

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

enum OrderStatus { incoming, picking, ready }

class OrderItem {
  final String id;
  final String name;
  final String weight;
  final String shelfLocation;
  final int quantity;
  bool isPicked;

  OrderItem({
    required this.id,
    required this.name,
    required this.weight,
    required this.shelfLocation,
    required this.quantity,
    this.isPicked = false,
  });
}

class PickerOrder {
  final String id;
  final String number;
  final String customerName;
  final String customerPhone;
  final String address;
  final String comment;
  final String createdAt;
  final int minutesElapsed;
  OrderStatus status;
  final List<OrderItem> items;

  PickerOrder({
    required this.id,
    required this.number,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.comment,
    required this.createdAt,
    required this.minutesElapsed,
    required this.status,
    required this.items,
  });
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
        fontFamily: 'Roboto',
      ),
      home: const PickerDashboardScreen(),
    );
  }
}

class PickerDashboardScreen extends StatefulWidget {
  const PickerDashboardScreen({super.key});

  @override
  State<PickerDashboardScreen> createState() => PickerDashboardScreenState();
}

class PickerDashboardScreenState extends State<PickerDashboardScreen> {
  OrderStatus selectedTab = OrderStatus.incoming;
  String? selectedOrderId;

  final List<PickerOrder> ordersList = [
    PickerOrder(
      id: '1',
      number: 'DF-4082',
      customerName: 'Алексей Смирнов',
      customerPhone: '+7 (914) 234-56-78',
      address: 'ул. Ленина, д. 14, кв. 45 (подъезд 2, этаж 5)',
      comment: 'Домофон не работает, позвоните за 2 минуты',
      createdAt: '14:20',
      minutesElapsed: 2,
      status: OrderStatus.incoming,
      items: [
        OrderItem(
            id: 'i1',
            name: 'Молоко Простоквашино 3.2%',
            weight: '930 мл',
            shelfLocation: 'Холодильник А • Полка 2',
            quantity: 2),
        OrderItem(
            id: 'i2',
            name: 'Хлеб Бородинский нарезка',
            weight: '300 г',
            shelfLocation: 'Ряд 1 • Стеллаж 4',
            quantity: 1),
        OrderItem(
            id: 'i3',
            name: 'Бананы Эквадор спелые',
            weight: '1 кг',
            shelfLocation: 'Овощи/Фрукты • Зона Б',
            quantity: 1),
        OrderItem(
            id: 'i4',
            name: 'Сыр Российский фасованный',
            weight: '200 г',
            shelfLocation: 'Холодильник Б • Полка 1',
            quantity: 3),
      ],
    ),
    PickerOrder(
      id: '2',
      number: 'DF-4081',
      customerName: 'Мария Иванова',
      customerPhone: '+7 (924) 888-11-22',
      address: 'ул. Советская, д. 5, кв. 12',
      comment: 'Положите, пожалуйста, пакеты отдельно для бытовой химии',
      createdAt: '14:15',
      minutesElapsed: 7,
      status: OrderStatus.picking,
      items: [
        OrderItem(
            id: 'i5',
            name: 'Кофе зерновой Lavazza Oro',
            weight: '250 г',
            shelfLocation: 'Ряд 3 • Стеллаж 1',
            quantity: 1,
            isPicked: true),
        OrderItem(
            id: 'i6',
            name: 'Средство для мытья посуды Fairy',
            weight: '450 мл',
            shelfLocation: 'Ряд 6 • Стеллаж 2',
            quantity: 1,
            isPicked: false),
        OrderItem(
            id: 'i7',
            name: 'Яйцо куриное С0',
            weight: '10 шт',
            shelfLocation: 'Холодильник А • Полка 4',
            quantity: 2,
            isPicked: false),
      ],
    ),
    PickerOrder(
      id: '3',
      number: 'DF-4079',
      customerName: 'Дмитрий Козлов',
      customerPhone: '+7 (914) 555-00-99',
      address: 'пр-т Кирова, д. 22, офис 304',
      comment: '',
      createdAt: '14:05',
      minutesElapsed: 17,
      status: OrderStatus.ready,
      items: [
        OrderItem(
            id: 'i8',
            name: 'Вода питьевая Святой Источник',
            weight: '1.5 л',
            shelfLocation: 'Ряд 2 • Паллета',
            quantity: 4,
            isPicked: true),
        OrderItem(
            id: 'i9',
            name: 'Печенье Юбилейное молочное',
            weight: '313 г',
            shelfLocation: 'Ряд 4 • Стеллаж 3',
            quantity: 2,
            isPicked: true),
      ],
    ),
  ];

  List<PickerOrder> get filteredOrders =>
      ordersList.where((o) => o.status == selectedTab).toList();

  PickerOrder? get currentOrder {
    if (filteredOrders.isEmpty) return null;
    try {
      return filteredOrders.firstWhere((o) => o.id == selectedOrderId);
    } catch (e) {
      return filteredOrders.first;
    }
  }

  void advanceOrderStatus(PickerOrder order) {
    setState(() {
      if (order.status == OrderStatus.incoming) {
        order.status = OrderStatus.picking;
        selectedTab = OrderStatus.picking;
        selectedOrderId = order.id;
      } else if (order.status == OrderStatus.picking) {
        order.status = OrderStatus.ready;
        selectedTab = OrderStatus.ready;
        selectedOrderId = order.id;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 800;

        return Scaffold(
          appBar: buildAppBar(),
          body: isDesktop ? buildDesktopLayout() : buildMobileLayout(),
        );
      },
    );
  }

  PreferredSizeWidget buildAppBar() {
    int countNew =
        ordersList.where((o) => o.status == OrderStatus.incoming).length;
    int countPicking =
        ordersList.where((o) => o.status == OrderStatus.picking).length;
    int countReady =
        ordersList.where((o) => o.status == OrderStatus.ready).length;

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
          const Text(
            'Сборка • Даркстор №1',
            style: TextStyle(
                color: WoltColors.textMain,
                fontSize: 16,
                fontWeight: FontWeight.w600),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(54),
        child: Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: WoltColors.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              buildTabChip('Новые ($countNew)', OrderStatus.incoming),
              const SizedBox(width: 8),
              buildTabChip('В работе ($countPicking)', OrderStatus.picking),
              const SizedBox(width: 8),
              buildTabChip('Готовые ($countReady)', OrderStatus.ready),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildTabChip(String label, OrderStatus status) {
    final bool isSelected = selectedTab == status;
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedTab = status;
          selectedOrderId = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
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
            fontSize: 14,
          ),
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
            style: TextStyle(color: WoltColors.textSecondary, fontSize: 16)),
      );
    }

    return Row(
      children: [
        SizedBox(
          width: 380,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (ctx, idx) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = orders[index];
              final isSelected = activeOrder?.id == order.id;
              return OrderCard(
                order: order,
                isSelected: isSelected,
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
                  onToggleItem: (item) =>
                      setState(() => item.isPicked = !item.isPicked),
                  onAdvanceStatus: () => advanceOrderStatus(activeOrder),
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
            style: TextStyle(color: WoltColors.textSecondary, fontSize: 16)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      separatorBuilder: (ctx, idx) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final order = orders[index];
        return OrderCard(
          order: order,
          isSelected: false,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (routeCtx) => Scaffold(
                  appBar: AppBar(
                    backgroundColor: WoltColors.surface,
                    surfaceTintColor: Colors.transparent,
                    title: Text('Заказ ${order.number}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 18)),
                  ),
                  body: StatefulBuilder(
                    builder: (ctx, setModalState) {
                      return OrderDetailPane(
                        order: order,
                        onToggleItem: (item) {
                          setState(() => item.isPicked = !item.isPicked);
                          setModalState(() {});
                        },
                        onAdvanceStatus: () {
                          advanceOrderStatus(order);
                          Navigator.pop(context);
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
    );
  }
}

class OrderCard extends StatelessWidget {
  final PickerOrder order;
  final bool isSelected;
  final VoidCallback onTap;

  const OrderCard({
    super.key,
    required this.order,
    required this.isSelected,
    required this.onTap,
  });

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
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  order.number,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: WoltColors.textMain),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: order.status == OrderStatus.ready
                        ? WoltColors.statusReadyBg
                        : WoltColors.statusNewBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${order.minutesElapsed} мин назад',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: order.status == OrderStatus.ready
                          ? WoltColors.statusReadyText
                          : WoltColors.statusNewText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              order.address,
              style: const TextStyle(
                  fontSize: 14,
                  color: WoltColors.textMain,
                  fontWeight: FontWeight.w500),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.shopping_bag_outlined,
                    size: 16, color: WoltColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  '$totalItems шт. • ${order.customerName}',
                  style: const TextStyle(
                      fontSize: 13, color: WoltColors.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class OrderDetailPane extends StatelessWidget {
  final PickerOrder order;
  final Function(OrderItem) onToggleItem;
  final VoidCallback onAdvanceStatus;

  const OrderDetailPane({
    super.key,
    required this.order,
    required this.onToggleItem,
    required this.onAdvanceStatus,
  });

  @override
  Widget build(BuildContext context) {
    final bool allPicked = order.items.every((item) => item.isPicked);
    final bool isPicking = order.status == OrderStatus.picking;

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
                  border: Border.all(color: WoltColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(order.customerName,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        Text(order.customerPhone,
                            style: const TextStyle(
                                fontSize: 15,
                                color: WoltColors.primary,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 18, color: WoltColors.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                            child: Text(order.address,
                                style: const TextStyle(
                                    fontSize: 15, color: WoltColors.textMain))),
                      ],
                    ),
                    if (order.comment.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: WoltColors.statusNewBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Комментарий: ${order.comment}',
                          style: const TextStyle(
                              color: WoltColors.statusNewText,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Состав заказа (по маршруту)',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: WoltColors.textMain),
              ),
              const SizedBox(height: 12),
              ...order.items.map((item) => buildItemRow(item, isPicking)),
            ],
          ),
        ),
        if (order.status != OrderStatus.ready)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: WoltColors.surface,
              border: Border(top: BorderSide(color: WoltColors.border)),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      (order.status == OrderStatus.incoming || allPicked)
                          ? WoltColors.primary
                          : WoltColors.border,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: (order.status == OrderStatus.incoming || allPicked)
                    ? onAdvanceStatus
                    : null,
                child: Text(
                  order.status == OrderStatus.incoming
                      ? 'Взять заказ в сборку'
                      : allPicked
                          ? 'Завершить сборку • Готово к выдаче'
                          : 'Отметьте все товары для завершения',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: (order.status == OrderStatus.incoming || allPicked)
                        ? Colors.white
                        : WoltColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget buildItemRow(OrderItem item, bool isPicking) {
    return GestureDetector(
      onTap: isPicking ? () => onToggleItem(item) : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: item.isPicked ? WoltColors.background : WoltColors.surface,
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
                color:
                    item.isPicked ? WoltColors.border : WoltColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${item.quantity}x',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: item.isPicked
                      ? WoltColors.textSecondary
                      : WoltColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: item.isPicked
                          ? WoltColors.textSecondary
                          : WoltColors.textMain,
                      decoration:
                          item.isPicked ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.weight} • ${item.shelfLocation}',
                    style: const TextStyle(
                        fontSize: 13, color: WoltColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (isPicking)
              Checkbox(
                value: item.isPicked,
                activeColor: WoltColors.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6)),
                onChanged: (val) => onToggleItem(item),
              ),
          ],
        ),
      ),
    );
  }
}
