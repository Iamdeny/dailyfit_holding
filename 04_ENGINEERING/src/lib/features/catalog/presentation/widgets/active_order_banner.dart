import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../orders/data/datasources/order_remote_data_source.dart';
import '../../../orders/presentation/pages/order_tracking_page.dart';

class ActiveOrderBanner extends StatefulWidget {
  const ActiveOrderBanner({super.key});

  @override
  State<ActiveOrderBanner> createState() => _ActiveOrderBannerState();
}

class _ActiveOrderBannerState extends State<ActiveOrderBanner> {
  Map<String, dynamic>? _activeOrder;
  Timer? _timer;

  static const _activeStatuses = {
    'created',
    'confirmed',
    'assembling',
    'ready',
    'courier_assigned',
    'delivering',
  };

  @override
  void initState() {
    super.initState();
    _fetchActiveOrder();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      _fetchActiveOrder();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchActiveOrder() async {
    try {
      final orders = await getIt<OrderRemoteDataSource>().listMyOrders();
      Map<String, dynamic>? found;
      for (final o in orders) {
        final st = (o['status']?.toString() ?? '').toLowerCase();
        if (_activeStatuses.contains(st)) {
          found = o;
          break;
        }
      }
      if (mounted) {
        setState(() => _activeOrder = found);
      }
    } catch (_) {}
  }

  (String title, String subtitle, IconData icon) _statusMeta(String status) {
    switch (status) {
      case 'assembling':
        return (
          'Собираем ваш заказ',
          'Сборщик уже в зале даркстора • ~12 мин',
          Icons.inventory_2_outlined,
        );
      case 'ready':
        return (
          'Заказ собран и ждёт курьера',
          'Передаём пакет в доставку • ~8 мин',
          Icons.shopping_bag_outlined,
        );
      case 'courier_assigned':
      case 'delivering':
        return (
          'Курьер уже в пути к вам',
          'Скоро будет у двери • ~5 мин',
          Icons.delivery_dining,
        );
      default:
        return (
          'Заказ принят даркстором',
          'Передаём в сборку • ~15 мин',
          Icons.bolt,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _activeOrder;
    if (order == null) return const SizedBox.shrink();

    final orderId = order['id']?.toString() ?? '';
    final status = (order['status']?.toString() ?? '').toLowerCase();
    final (title, subtitle, icon) = _statusMeta(status);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: WoltColors.primary,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OrderTrackingPage(
                  orderId: orderId.isNotEmpty ? orderId : null,
                ),
              ),
            ).then((_) => _fetchActiveOrder());
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
