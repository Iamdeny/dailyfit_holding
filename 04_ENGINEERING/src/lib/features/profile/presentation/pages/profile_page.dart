import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/phone_formatter.dart';
import '../../../../core/widgets/wolt_toast.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/pages/cart_page.dart';
import '../../../catalog/domain/catalog_repository.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../../orders/data/datasources/order_remote_data_source.dart';
import '../../../orders/presentation/pages/order_tracking_page.dart';
import '../widgets/profile_sheets.dart';
import '../widgets/profile_ui_widgets.dart';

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
      showWoltToast(
        context,
        'Состав заказа недоступен для повтора',
        icon: Icons.info_outline_rounded,
        iconColor: const Color(0xFFB76E00),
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
        showWoltToast(
          context,
          'Товары из этого заказа сейчас закончились на складе',
          icon: Icons.inventory_2_outlined,
          iconColor: const Color(0xFFB76E00),
        );
      }
    } catch (_) {
      if (!mounted) return;
      showWoltToast(
        context,
        'Не удалось повторить заказ',
        icon: Icons.error_outline_rounded,
        iconColor: WoltColors.statusOffText,
      );
    } finally {
      if (mounted) setState(() => _isRepeating = false);
    }
  }

  String _statusHeadline(String status) {
    switch (status) {
      case 'delivered':
        return 'Доставили за ~18 мин';
      case 'cancelled':
        return 'Заказ отменён';
      case 'delivering':
        return 'Курьер уже в пути';
      case 'assembling':
        return 'Собираем ваш заказ';
      default:
        return 'Заказ принят';
    }
  }

  String _formatDateTime(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$d.$mo.$y в $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WoltColors.background,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<AuthBloc, AuthState>(
          builder: (context, state) {
            String displayName = 'Покупатель';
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

            final uniqueBoughtIds = <String>{};
            for (final o in _orders) {
              if (o['status']?.toString() == 'delivered') {
                final items = (o['items'] as List?) ?? const [];
                for (final it in items) {
                  final pid = it['product_id']?.toString() ?? '';
                  if (pid.isNotEmpty) uniqueBoughtIds.add(pid);
                }
              }
            }

            return RefreshIndicator(
              onRefresh: _loadOrders,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                children: [
                  ProfileHeaderBlock(
                    displayName: displayName,
                    displayPhone: displayPhone,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'История заказов',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: WoltColors.textMain,
                        ),
                      ),
                      InkWell(
                        onTap: () => showProfileOrdersSheet(
                          context: context,
                          orders: _orders,
                          statusHeadline: _statusHeadline,
                          formatDateTime: _formatDateTime,
                          onRepeatOrder: _repeatOrder,
                          onReloadOrders: _loadOrders,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          child: Row(
                            children: [
                              Text(
                                'Посмотреть',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: WoltColors.textSecondary,
                                ),
                              ),
                              SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: WoltColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_isLoadingOrders)
                    const SizedBox(
                      height: 88,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_orders.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: WoltColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: WoltColors.border),
                      ),
                      child: const Text(
                        'Здесь появятся ваши заказы из даркстора',
                        style: TextStyle(
                          fontSize: 13,
                          color: WoltColors.textSecondary,
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _orders.take(5).length,
                        separatorBuilder: (c, i) => const SizedBox(width: 10),
                        itemBuilder: (ctx, idx) {
                          final o = _orders[idx];
                          final id = o['id']?.toString() ?? '';
                          final status = o['status']?.toString() ?? '';
                          final total =
                              (o['total_amount'] as num?)?.toDouble() ?? 0.0;
                          final createdAt = _formatDateTime(
                            o['created_at']?.toString() ?? '',
                          );
                          final isDone = status == 'delivered';
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (c) =>
                                      OrderTrackingPage(orderId: id),
                                ),
                              ).then((_) => _loadOrders());
                            },
                            child: Container(
                              width: 270,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: WoltColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: WoltColors.border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isDone
                                          ? WoltColors.statusReadyBg
                                          : WoltColors.primaryLight,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      isDone
                                          ? Icons.check_circle_rounded
                                          : Icons.shopping_bag_rounded,
                                      color: isDone
                                          ? WoltColors.statusReadyText
                                          : WoltColors.primary,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          _statusHeadline(status),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: WoltColors.textMain,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${total.toRub()} • $createdAt',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: WoltColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 24),
                  const Text(
                    'Вам приглянулось',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: WoltColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 12),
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
                            child: ProfileFeatureCard(
                              title: 'Уже\nзаказывали',
                              subtitle: '${uniqueBoughtIds.length} товаров',
                              icon: Icons.replay_circle_filled_rounded,
                              onTap: () => showProfileOrdersSheet(
                                context: context,
                                orders: _orders,
                                statusHeadline: _statusHeadline,
                                formatDateTime: _formatDateTime,
                                onRepeatOrder: _repeatOrder,
                                onReloadOrders: _loadOrders,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ProfileFeatureCard(
                              title: 'Мои\nадреса',
                              subtitle: '$addrCount сохран.',
                              icon: Icons.location_on_rounded,
                              onTap: () => showProfileAddressesSheet(context),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Связаться с нами',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: WoltColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ProfilePillButton(
                      icon: Icons.chat_bubble_rounded,
                      label: 'Поддержка',
                      onTap: () => showProfileInfoSheet(
                        context,
                        'Служба заботы DailyFood',
                        'Даркстор в г. Мирный работает ежедневно по расписанию точки. Если возник вопрос по составу заказа или доставке, откройте активный заказ или позвоните на горячую линию склада: +7 (914) 000-00-00.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const ProfileSectionTitle(title: 'Тоже нужное'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ProfilePillButton(
                        label: 'Адреса',
                        onTap: () => showProfileAddressesSheet(context),
                      ),
                      ProfilePillButton(
                        label: 'Возвраты',
                        onTap: () => showProfileInfoSheet(
                          context,
                          'Возвраты',
                          'Вы можете отменить заказ бесплатно до момента его передачи курьеру. Если товар ненадлежащего качества, свяжитесь с поддержкой в течение 24 часов — мы вернём стоимость на карту.',
                        ),
                      ),
                      ProfilePillButton(
                        label: 'Вопросы и ответы',
                        onTap: () => showProfileInfoSheet(
                          context,
                          'Вопросы и ответы',
                          '• Доставка по г. Мирный занимает от 15 до 25 минут.\n• Порог бесплатной доставки зависит от выбранного даркстора.\n• Все товары проверяются по срокам годности перед сборкой.',
                        ),
                      ),
                      ProfilePillButton(
                        label: 'Правила и соглашения',
                        onTap: () => showProfileInfoSheet(
                          context,
                          'Правила и соглашения',
                          'Условия дистанционной продажи товаров и экспресс-доставки DailyFood в г. Мирный.',
                        ),
                      ),
                      ProfilePillButton(
                        label: 'Политика конфиденциальности',
                        onTap: () => showProfileInfoSheet(
                          context,
                          'Политика конфиденциальности',
                          'Мы используем номер телефона и адрес доставки исключительно для выполнения и отслеживания ваших заказов.',
                        ),
                      ),
                      ProfilePillButton(
                        label: 'Стать курьером-партнёром',
                        onTap: () => showProfileInfoSheet(
                          context,
                          'Работа в DailyFood (Мирный)',
                          'Ищем пеших, вело- и автокурьеров, а также сборщиков заказов в даркстор г. Мирный. Гибкий график смен и ежедневные выплаты.',
                        ),
                      ),
                      ProfilePillButton(
                        label: 'Выйти из аккаунта',
                        isDanger: true,
                        onTap: () {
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
                    ],
                  ),
                  const SizedBox(height: 20),
                  const ProfileLegalFooter(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
