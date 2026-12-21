import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/utils/phone_formatter.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/login_page.dart';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WoltColors.background,
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Профиль',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: WoltColors.primary),
            onPressed: _loadOrders,
          ),
        ],
      ),
      body: BlocBuilder<AuthBloc, AuthState>(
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
              padding: const EdgeInsets.all(16),
              children: [
                // Карточка покупателя
                Container(
                  padding: const EdgeInsets.all(20),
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
                          color: WoltColors.primaryLight,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.person_outline,
                          size: 30,
                          color: WoltColors.primary,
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
                const SizedBox(height: 20),

                // Мои заказы
                const Text(
                  'Мои заказы',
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
                                        horizontal: 8, vertical: 3),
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
                                  const Icon(Icons.chevron_right,
                                      size: 18,
                                      color: WoltColors.textSecondary),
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
                              if (createdAt.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  createdAt,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: WoltColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 24),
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
                        MaterialPageRoute(builder: (_) => const LoginPage()),
                        (route) => false,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }
}
