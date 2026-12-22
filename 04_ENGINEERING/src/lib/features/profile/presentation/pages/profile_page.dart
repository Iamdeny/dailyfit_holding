import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/utils/phone_formatter.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/pages/cart_page.dart';
import '../../../catalog/domain/catalog_repository.dart';
import '../../../catalog/presentation/pages/address_map_picker_page.dart';
import '../../../dark_store/domain/models/saved_address.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../../orders/data/datasources/order_remote_data_source.dart';
import '../../../orders/presentation/pages/order_tracking_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _ordersDataSource = OrderRemoteDataSource(getIt<Dio>());
  List<Map<String, dynamic>> _orders = [];
  bool _isLoadingOrders = true;
  bool _isRepeating = false;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => _isLoadingOrders = true);
    try {
      final list = await _ordersDataSource.listMyOrders();
      if (!mounted) return;
      setState(() {
        _orders = list;
        _isLoadingOrders = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingOrders = false);
    }
  }

  Future<void> _repeatOrder(Map<String, dynamic> order) async {
    if (_isRepeating) return;
    final rawItems = (order['items'] as List?) ?? const [];
    if (rawItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Состав заказа недоступен для повтора')),
      );
      return;
    }

    setState(() => _isRepeating = true);
    try {
      final catalog = await getIt<CatalogRepository>().getFoodItems();
      if (!mounted) return;
      final catalogMap = {for (final f in catalog) f.id: f};
      final cartBloc = context.read<CartBloc>();
      int addedCount = 0;

      for (final raw in rawItems) {
        final pid = raw['product_id']?.toString() ?? '';
        final qty = (raw['quantity'] as num?)?.toInt() ?? 1;
        final product = catalogMap[pid];
        if (product != null &&
            product.isAvailable &&
            product.availableQuantity > 0) {
          final allowed =
              qty > product.availableQuantity ? product.availableQuantity : qty;
          for (int i = 0; i < allowed; i++) {
            cartBloc.add(AddFoodToCart(product));
          }
          addedCount += allowed;
        }
      }

      if (!mounted) return;
      if (addedCount > 0) {
        HapticFeedback.mediumImpact();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CartPage()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Товары из этого заказа сейчас закончились на складе'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось повторить заказ')),
      );
    } finally {
      if (mounted) setState(() => _isRepeating = false);
    }
  }

  String _statusText(String status) {
    switch (status) {
      case 'created':
      case 'confirmed':
        return 'Принят';
      case 'assembling':
        return 'Собирается';
      case 'ready':
      case 'courier_assigned':
        return 'Собран';
      case 'delivering':
        return 'В пути';
      case 'delivered':
        return 'Доставлен';
      case 'cancelled':
        return 'Отменён';
      default:
        return status;
    }
  }

  Color _statusBg(String status) {
    if (status == 'delivered') return WoltColors.statusReadyBg;
    if (status == 'cancelled') return WoltColors.statusOffBg;
    return WoltColors.primaryLight;
  }

  Color _statusFg(String status) {
    if (status == 'delivered') return WoltColors.statusReadyText;
    if (status == 'cancelled') return WoltColors.statusOffText;
    return WoltColors.primary;
  }

  String _formatDateTime(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$d.$mo.$y • $h:$m';
  }

  IconData _iconForAddressLabel(String label) {
    if (label == 'Дом') return Icons.home_outlined;
    if (label == 'Работа') return Icons.work_outline;
    return Icons.location_on_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final deliveredCount =
        _orders.where((o) => o['status']?.toString() == 'delivered').length;

    return Scaffold(
      backgroundColor: WoltColors.background,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<AuthBloc, AuthState>(
          builder: (context, state) {
            String displayName = 'Покупатель DailyFood';
            String displayPhone = '';

            if (state is Authenticated) {
              final user = state.user;
              final savedName =
                  user.userMetadata?['name']?.toString().trim() ?? '';
              if (savedName.isNotEmpty) {
                displayName = savedName;
              }
              displayPhone = PhoneUtils.formatDisplay(user.phone);
            }

            return RefreshIndicator(
              onRefresh: _loadOrders,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Профиль',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: WoltColors.textMain,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: WoltColors.primary,
                        ),
                        tooltip: 'Обновить заказы',
                        onPressed: _loadOrders,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Карточка профиля покупателя в стиле Wolt
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: WoltColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: WoltColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: WoltColors.primary,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            displayName.isNotEmpty
                                ? displayName.characters.first.toUpperCase()
                                : 'D',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (displayPhone.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  displayPhone,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: WoltColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Быстрые плитки статистики Wolt
                  BlocBuilder<DarkStoreBloc, DarkStoreState>(
                    builder: (context, dsState) {
                      final addrCount = dsState is DarkStoreLoaded
                          ? dsState.savedAddresses.length
                          : (dsState is DarkStoreError
                              ? dsState.savedAddresses.length
                              : 0);

                      return Row(
                        children: [
                          Expanded(
                            child: _statTile(
                              icon: Icons.shopping_bag_outlined,
                              value: '$deliveredCount',
                              label: 'Доставлено заказов',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _statTile(
                              icon: Icons.location_on_outlined,
                              value: '$addrCount',
                              label: 'Мои адреса',
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),

                  // Управление адресами доставки прямо из профиля
                  BlocBuilder<DarkStoreBloc, DarkStoreState>(
                    builder: (context, dsState) {
                      final bloc = context.read<DarkStoreBloc>();
                      final addresses = dsState is DarkStoreLoaded
                          ? dsState.savedAddresses
                          : (dsState is DarkStoreError
                              ? dsState.savedAddresses
                              : const <SavedAddress>[]);
                      final activeId = dsState is DarkStoreLoaded
                          ? dsState.activeAddress?.id
                          : (dsState is DarkStoreError
                              ? dsState.activeAddress?.id
                              : null);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Адреса доставки',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: WoltColors.primary,
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => BlocProvider.value(
                                        value: bloc,
                                        child: const AddressMapPickerPage(),
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text(
                                  'Добавить',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (addresses.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: WoltColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: WoltColors.border),
                              ),
                              child: const Text(
                                'Укажите домашний или рабочий адрес для быстрой доставки',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: WoltColors.textSecondary,
                                ),
                              ),
                            )
                          else
                            ...addresses.map((addr) {
                              final isSelected = addr.id == activeId;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? WoltColors.primary
                                        : WoltColors.border,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: ListTile(
                                  dense: true,
                                  leading: Icon(
                                    _iconForAddressLabel(addr.label),
                                    color: WoltColors.primary,
                                  ),
                                  title: Text(
                                    '${addr.label} • ${addr.address}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  trailing: isSelected
                                      ? const Icon(
                                          Icons.check_circle,
                                          size: 20,
                                          color: WoltColors.primary,
                                        )
                                      : IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: WoltColors.textSecondary,
                                          ),
                                          onPressed: () => bloc.add(
                                            DeleteSavedAddressRequested(
                                                addr.id),
                                          ),
                                        ),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    bloc.add(
                                      SelectSavedAddressRequested(addr.id),
                                    );
                                  },
                                ),
                              );
                            }),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
// История заказов с повтором в 1 клик
                  const Text(
                    'История заказов',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (_isLoadingOrders)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_orders.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: WoltColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: WoltColors.border),
                      ),
                      child: const Center(
                        child: Text(
                          'У вас пока нет оформленных заказов',
                          style: TextStyle(color: WoltColors.textSecondary),
                        ),
                      ),
                    )
                  else
                    ..._orders.map((o) {
                      final id = o['id']?.toString() ?? '';
                      final shortNum = id.length >= 6
                          ? 'DF-${id.substring(0, 6).toUpperCase()}'
                          : 'DF-$id';
                      final status = o['status']?.toString() ?? '';
                      final address = o['delivery_address']?.toString() ?? '';
                      final total =
                          (o['total_amount'] as num?)?.toDouble() ?? 0.0;
                      final createdAt =
                          _formatDateTime(o['created_at']?.toString() ?? '');
                      final canRepeat =
                          status == 'delivered' || status == 'cancelled';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => OrderTrackingPage(orderId: id),
                              ),
                            );
                            _loadOrders();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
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
                                    Text(
                                      shortNum,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _statusBg(status),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _statusText(status),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _statusFg(status),
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '${total.toStringAsFixed(0)} ₽',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.chevron_right,
                                      size: 18,
                                      color: WoltColors.textSecondary,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  address,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: WoltColors.textMain,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      createdAt,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: WoltColors.textSecondary,
                                      ),
                                    ),
                                    if (canRepeat)
                                      SizedBox(
                                        height: 30,
                                        child: TextButton.icon(
                                          style: TextButton.styleFrom(
                                            backgroundColor:
                                                WoltColors.primaryLight,
                                            foregroundColor: WoltColors.primary,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          onPressed: () => _repeatOrder(o),
                                          icon: const Icon(
                                            Icons.replay_rounded,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            'Повторить',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: WoltColors.statusOffText,
                        side: const BorderSide(color: WoltColors.statusOffText),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.logout),
                      label: const Text(
                        'Выйти из аккаунта',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () {
                        context.read<AuthBloc>().add(SignOutRequested());
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (ctx) => const LoginPage(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _statTile({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WoltColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WoltColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: WoltColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: WoltColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: WoltColors.textMain,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: WoltColors.textSecondary,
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
