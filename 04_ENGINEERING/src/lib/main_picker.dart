import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/wolt_colors.dart';
import 'core/widgets/ru_phone_field.dart';
import 'picker/models/picker_models.dart';
import 'picker/screens/picker_profile_tab.dart';
import 'picker/widgets/picker_order_widgets.dart';
import 'core/services/realtime_sse_service.dart';
import 'core/widgets/wolt_toast.dart';

void main() {
  runApp(const DailyFoodPickerApp());
}

class DailyFoodPickerApp extends StatelessWidget {
  const DailyFoodPickerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Северокат — Сборщик',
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
  State<PickerLoginScreen> createState() => _PickerLoginScreenState();
}

class _PickerLoginScreenState extends State<PickerLoginScreen> {
  final TextEditingController _phoneCtrl =
      TextEditingController(text: '+7 (999) 000-11-22');
  final TextEditingController _codeCtrl = TextEditingController();
  final PickerApi _api = PickerApi();
  bool _isLoading = false;
  bool _isPhoneComplete = true;
  bool _codeSent = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _phoneCtrl.addListener(_onPhoneChanged);
  }

  void _onPhoneChanged() {
    final digits = RuPhoneField.extractDigits(_phoneCtrl.text);
    final complete = digits.length == 11;
    if (complete != _isPhoneComplete) {
      setState(() => _isPhoneComplete = complete);
    }
  }

  @override
  void dispose() {
    _phoneCtrl.removeListener(_onPhoneChanged);
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final cleanPhone = RuPhoneField.extractDigits(_phoneCtrl.text);
    if (cleanPhone.length != 11 || !cleanPhone.startsWith('7')) {
      setState(() {
        _errorText = 'Введите корректный номер телефона РФ (11 цифр)';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    try {
      if (!_codeSent) {
        final devCode = await _api.requestOtp(cleanPhone);
        if (!mounted) return;
        setState(() {
          _codeSent = true;
          if (devCode != null && devCode.isNotEmpty) {
            _codeCtrl.text = devCode;
          }
        });
        return;
      }

      if (_codeCtrl.text.trim().length < 4) {
        setState(() => _errorText = 'Введите 4-значный код подтверждения');
        return;
      }

      await _api.verifyOtp(cleanPhone, _codeCtrl.text);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => PickerDashboardScreen(api: _api)),
      );
    } catch (e) {
      setState(() => _errorText = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Container(
          width: 380,
          margin: const EdgeInsets.all(16),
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
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Северокат',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Вход для сборщика',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Введите телефон сотрудника даркстора',
                style: TextStyle(color: WoltColors.textSecondary),
              ),
              const SizedBox(height: 20),
              RuPhoneField(
                controller: _phoneCtrl,
                labelText: 'Телефон сотрудника',
              ),
              if (_codeSent) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _codeCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 10),
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: '4-значный код подтверждения',
                    hintText: '••••',
                    filled: true,
                    fillColor: WoltColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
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
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed:
                      (_isLoading || !_isPhoneComplete) ? null : _handleLogin,
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _codeSent ? 'Подтвердить и войти' : 'Получить код',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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
  State<PickerDashboardScreen> createState() => _PickerDashboardScreenState();
}

class _PickerDashboardScreenState extends State<PickerDashboardScreen> {
  int _navIndex = 0; // 0 — Сборка, 1 — Профиль смены
  String _selectedTab = 'confirmed'; // confirmed, assembling, ready
  String? _selectedOrderId;
  List<PickerOrder> _allOrders = [];
  bool _isLoading = true;
  bool _isActionLoading = false;
  Timer? _pollTimer;
  RealtimeSseService? _sse;
  final ValueNotifier<int> _ordersRevision = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _loadOrders();

    // Подписка на мгновенные события SSE с Go-бэкенда
    _sse = RealtimeSseService(
      streamUrl: '${PickerApi.baseUrl}/events/stream',
      onEvent: (ev) {
        if (!mounted || _isActionLoading) return;
        if (widget.api.activeDarkStoreId.isEmpty ||
            ev.darkStoreId.isEmpty ||
            ev.darkStoreId == widget.api.activeDarkStoreId) {
          _loadOrders(silent: true);
        }
      },
    )..start();

    // Резервный страховочный поллинг раз в 30 сек на случай обрыва мобильной сети
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && !_isActionLoading) {
        _loadOrders(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _sse?.dispose();
    _pollTimer?.cancel();
    _ordersRevision.dispose();
    super.dispose();
  }

  Future<void> _loadOrders({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final list = await widget.api.fetchOrders();

      final pickedMap = <String, Set<String>>{};
      for (final oldOrder in _allOrders) {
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

      final oldNewCount = _allOrders
          .where((o) => o.status == 'confirmed' || o.status == 'created')
          .length;
      final incomingNewCount = list
          .where((o) => o.status == 'confirmed' || o.status == 'created')
          .length;

      if (silent && incomingNewCount > oldNewCount) {
        HapticFeedback.heavyImpact();
        const MethodChannel('dailyfood/alerts').invokeMethod('newOrderAlert');
        if (mounted) {
          final incomingOrders = list
              .where((o) => o.status == 'confirmed' || o.status == 'created')
              .toList();
          final newestOrder =
              incomingOrders.isNotEmpty ? incomingOrders.first : null;

          showWoltToast(
            context,
            newestOrder != null
                ? 'Новый заказ ${newestOrder.shortNumber} на сборку!'
                : 'Поступил новый заказ на сборку!',
            icon: Icons.inventory_2_rounded,
            iconColor: WoltColors.primary,
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _allOrders = list;
        _isLoading = false;
      });
      _ordersRevision.value++;
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      if (!silent) {
        if (!silent) {
          showWoltToast(
            context,
            e.toString().replaceAll('Exception: ', ''),
            icon: Icons.error_outline,
            iconColor: WoltColors.statusOffText,
          );
        }
      }
    }
  }

  List<PickerOrder> get _filteredOrders {
    if (_selectedTab == 'confirmed') {
      return _allOrders
          .where((o) => o.status == 'confirmed' || o.status == 'created')
          .toList();
    }
    return _allOrders.where((o) => o.status == _selectedTab).toList();
  }

  PickerOrder? get _currentOrder {
    if (_filteredOrders.isEmpty) return null;
    try {
      return _filteredOrders.firstWhere((o) => o.id == _selectedOrderId);
    } catch (_) {
      return _filteredOrders.first;
    }
  }

  Future<void> _handleAdvanceStatus(PickerOrder order) async {
    if (_isActionLoading) return;
    setState(() => _isActionLoading = true);
    try {
      if (order.status == 'confirmed' || order.status == 'created') {
        await widget.api.takeOrderToAssemble(order.id);
        _selectedTab = 'assembling';
        _selectedOrderId = order.id;
      } else if (order.status == 'assembling') {
        await widget.api.markOrderReady(order.id);
        _selectedTab = 'ready';
        _selectedOrderId = order.id;
      }
      await _loadOrders();
    } catch (e) {
      if (mounted) {
        showWoltToast(
          context,
          e.toString().replaceAll('Exception: ', ''),
          icon: Icons.error_outline,
          iconColor: WoltColors.statusOffText,
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 800;

        return Scaffold(
          appBar: _buildAppBar(),
          body: _navIndex == 1
              ? PickerProfileTab(
                  staffPhone: widget.api.staffPhone,
                  orders: _allOrders,
                  onLogout: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PickerLoginScreen(),
                      ),
                    );
                  },
                )
              : (_isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : (isDesktop ? _buildDesktopLayout() : _buildMobileLayout())),
          bottomNavigationBar: NavigationBar(
            backgroundColor: WoltColors.surface,
            indicatorColor: WoltColors.primaryLight,
            selectedIndex: _navIndex,
            onDestinationSelected: (idx) => setState(() => _navIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon:
                    Icon(Icons.inventory_2, color: WoltColors.primary),
                label: 'Сборка',
              ),
              NavigationDestination(
                icon: Icon(Icons.badge_outlined),
                selectedIcon: Icon(Icons.badge, color: WoltColors.primary),
                label: 'Профиль смены',
              ),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final countNew = _allOrders
        .where((o) => o.status == 'confirmed' || o.status == 'created')
        .length;
    final countPicking =
        _allOrders.where((o) => o.status == 'assembling').length;
    final countReady = _allOrders.where((o) => o.status == 'ready').length;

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
              'Северокат',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            _navIndex == 0 ? 'Терминал сборки' : 'Профиль смены',
            style: const TextStyle(
              color: WoltColors.textMain,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh, color: WoltColors.primary),
          tooltip: 'Обновить заказы',
          onPressed: _loadOrders,
        ),
        const SizedBox(width: 8),
      ],
      bottom: _navIndex == 1
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(54),
              child: Container(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: WoltColors.border)),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    _buildTabChip('Новые ($countNew)', 'confirmed'),
                    const SizedBox(width: 8),
                    _buildTabChip('В работе ($countPicking)', 'assembling'),
                    const SizedBox(width: 8),
                    _buildTabChip('Готовые ($countReady)', 'ready'),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTabChip(String label, String status) {
    final bool isSelected = _selectedTab == status;
    return GestureDetector(
      onTap: () => setState(() {
        _selectedTab = status;
        _selectedOrderId = null;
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
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Future<void> _handleExcludeItem(
    PickerOrder order,
    OrderItemModel item,
    String reason,
    bool markOutOfStock,
  ) async {
    if (_isActionLoading) return;
    setState(() => _isActionLoading = true);
    try {
      await widget.api.excludeOrderItem(
        orderId: order.id,
        itemId: item.id,
        reason: reason,
        markOutOfStock: markOutOfStock,
      );
      await _loadOrders();
      if (mounted) {
        showWoltToast(
          context,
          'Позиция «${item.name}» исключена',
          icon: Icons.check_circle_outline,
          iconColor: WoltColors.statusReadyText,
        );
      }
    } catch (e) {
      if (mounted) {
        showWoltToast(
          context,
          e.toString().replaceAll('Exception: ', ''),
          icon: Icons.error_outline,
          iconColor: WoltColors.statusOffText,
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Widget _buildDesktopLayout() {
    final orders = _filteredOrders;
    final activeOrder = _currentOrder;
    if (orders.isEmpty) {
      return const Center(
        child: Text(
          'В этой вкладке пока нет заказов',
          style: TextStyle(color: WoltColors.textSecondary, fontSize: 16),
        ),
      );
    }
    return Row(
      children: [
        SizedBox(
          width: 380,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (c, i) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = orders[index];
              return OrderCard(
                order: order,
                isSelected: activeOrder?.id == order.id,
                onTap: () => setState(() => _selectedOrderId = order.id),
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
                  isBusy: _isActionLoading,
                  onToggleItem: (item) =>
                      setState(() => item.isPicked = !item.isPicked),
                  onAdvanceStatus: () => _handleAdvanceStatus(activeOrder),
                  onExcludeItem: (item, reason, markOut) =>
                      _handleExcludeItem(activeOrder, item, reason, markOut),
                ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout() {
    final orders = _filteredOrders;
    if (orders.isEmpty) {
      return const Center(
        child: Text(
          'В этой вкладке пока нет заказов',
          style: TextStyle(color: WoltColors.textSecondary, fontSize: 16),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        separatorBuilder: (c, i) => const SizedBox(height: 12),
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
                    appBar: AppBar(title: Text('Заказ ${order.shortNumber}')),
                    body: ValueListenableBuilder<int>(
                      valueListenable: _ordersRevision,
                      builder: (ctx, _, __) {
                        final freshOrder = _allOrders.firstWhere(
                          (o) => o.id == order.id,
                          orElse: () => order,
                        );
                        return OrderDetailPane(
                          order: freshOrder,
                          isBusy: _isActionLoading,
                          onToggleItem: (item) {
                            setState(() => item.isPicked = !item.isPicked);
                            _ordersRevision.value++;
                          },
                          onAdvanceStatus: () async {
                            await _handleAdvanceStatus(freshOrder);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          onExcludeItem: (item, reason, markOut) async {
                            await _handleExcludeItem(
                              freshOrder,
                              item,
                              reason,
                              markOut,
                            );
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
