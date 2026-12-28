import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/wolt_colors.dart';
import 'courier/models/courier_models.dart';
import 'courier/screens/courier_auth_screen.dart';
import 'courier/screens/courier_profile_screen.dart';
import 'courier/widgets/courier_order_card.dart';

void main() {
  runApp(const DailyFoodCourierApp());
}

class DailyFoodCourierApp extends StatelessWidget {
  const DailyFoodCourierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Северокат — Курьер',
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

class CourierLoginScreen extends StatelessWidget {
  const CourierLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = CourierApi();
    return CourierAuthScreen(
      onRequestOtp: api.requestOtp,
      onLogin: api.verifyOtp,
      onRegister: api.registerCandidateWithOtp,
      onSuccessDestination: () => CourierDashboardScreen(api: api),
    );
  }
}

class CourierDashboardScreen extends StatefulWidget {
  final CourierApi api;
  const CourierDashboardScreen({super.key, required this.api});

  @override
  State<CourierDashboardScreen> createState() => _CourierDashboardScreenState();
}

class _CourierDashboardScreenState extends State<CourierDashboardScreen> {
  String _selectedTab = 'available'; // available, active
  List<CourierOrder> _allOrders = [];
  Set<String> _knownOrderIds = {};
  bool _isLoading = true;
  int _navIndex = 0; // 0 - Доставки, 1 - Профиль
  bool _isActionLoading = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && !_isActionLoading) {
        _loadOrders(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadOrders({bool silent = false}) async {
    if (!silent) {
      setState(() => _isLoading = true);
    }
    try {
      final list = await widget.api.fetchOrders();

      final incomingIds = list
          .where((o) => o.status == 'ready' || o.status == 'courier_assigned')
          .map((o) => o.id)
          .toSet();

      final hasNewIncoming = _knownOrderIds.isNotEmpty &&
          incomingIds.any((id) => !_knownOrderIds.contains(id));
      _knownOrderIds = incomingIds;

      if (!mounted) return;
      setState(() {
        _allOrders = list;
        _isLoading = false;
        if (!silent &&
            _selectedTab == 'available' &&
            !list.any((o) => o.isUnassignedReady) &&
            list.any((o) => o.status != 'delivered' && !o.isUnassignedReady)) {
          _selectedTab = 'active';
        }
      });

      if (hasNewIncoming) {
        HapticFeedback.heavyImpact();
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
                  _navIndex = 0;
                  _selectedTab = 'available';
                }),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      if (!silent) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  List<CourierOrder> get _visibleOrders {
    if (_selectedTab == 'available') {
      return _allOrders.where((o) => o.isUnassignedReady).toList();
    }
    return _allOrders
        .where((o) => o.status != 'delivered' && !o.isUnassignedReady)
        .toList();
  }

  Future<void> _handleNextStep(CourierOrder order) async {
    setState(() => _isActionLoading = true);
    try {
      if (order.status == 'ready') {
        if (order.courierId == null || order.courierId!.isEmpty) {
          await widget.api.assignOrder(order.id);
        }
        await widget.api.setOrderStatus(order.id, 'courier_assigned');
        _selectedTab = 'active';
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
      await _loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  void _copyAddress(String address) {
    Clipboard.setData(ClipboardData(text: address));
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Адрес скопирован: $address'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _callCustomer(String phone) async {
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

  Future<void> _openNavigator(CourierOrder order) async {
    await const MethodChannel('dailyfood/alerts').invokeMethod('openMaps', {
      'lat': order.latitude,
      'lon': order.longitude,
      'address': order.address,
    });
  }

  @override
  Widget build(BuildContext context) {
    final availableCount = _allOrders.where((o) => o.isUnassignedReady).length;
    final activeCount = _allOrders
        .where((o) => o.status != 'delivered' && !o.isUnassignedReady)
        .length;
    final deliveredOrders =
        _allOrders.where((o) => o.status == 'delivered').toList();
    final deliveredSum =
        deliveredOrders.fold<double>(0.0, (sum, o) => sum + o.totalAmount);
    final orders = _visibleOrders;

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
                'Северокат',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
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
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: WoltColors.primary),
            tooltip: 'Обновить',
            onPressed: () => _loadOrders(),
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
                _buildTabChip('На полке ($availableCount)', 'available'),
                const SizedBox(width: 10),
                _buildTabChip('Мои в доставке ($activeCount)', 'active'),
              ],
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : orders.isEmpty
              ? RefreshIndicator(
                  onRefresh: () => _loadOrders(),
                  child: ListView(
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.32,
                      ),
                      Center(
                        child: Text(
                          _selectedTab == 'available'
                              ? 'Готовых заказов на складе пока нет'
                              : 'У вас нет активных доставок',
                          style: const TextStyle(
                            color: WoltColors.textSecondary,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadOrders(),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return CourierOrderCard(
                        order: order,
                        isActionLoading: _isActionLoading,
                        onCopyAddress: () => _copyAddress(order.address),
                        onCallCustomer: () =>
                            _callCustomer(order.customerPhone),
                        onOpenNavigator: () => _openNavigator(order),
                        onNextStep: () => _handleNextStep(order),
                      );
                    },
                  ),
                ),
    );

    return Scaffold(
      body: _navIndex == 0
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
                _pollTimer?.cancel();
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const CourierLoginScreen()),
                );
              },
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        backgroundColor: WoltColors.surface,
        indicatorColor: WoltColors.primaryLight,
        onDestinationSelected: (idx) => setState(() => _navIndex = idx),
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

  Widget _buildTabChip(String label, String tab) {
    final selected = _selectedTab == tab;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = tab),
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
}
