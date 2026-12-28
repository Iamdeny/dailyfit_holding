import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/wolt_toast.dart';
import '../../data/datasources/order_remote_data_source.dart';
import '../widgets/tracking_stepper.dart';

class OrderTrackingPage extends StatefulWidget {
  final String? orderId;

  const OrderTrackingPage({super.key, this.orderId});

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  final _dataSource = OrderRemoteDataSource(getIt<Dio>());
  Timer? _pollTimer;

  String? _activeOrderId;
  Map<String, dynamic>? _order;
  List<dynamic> _items = [];
  bool _isLoading = true;
  bool _isCancelling = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _activeOrderId = widget.orderId;
    _loadOrderData();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted) _loadOrderData(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadOrderData({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      String? targetId = _activeOrderId;
      if (targetId == null || targetId.isEmpty) {
        final list = await _dataSource.listMyOrders();
        if (list.isEmpty) {
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _error = 'Активных заказов пока нет';
          });
          return;
        }
        targetId = list.first['id']?.toString();
        _activeOrderId = targetId;
      }

      final orderData = await _dataSource.getOrder(targetId!);
      final detailsData = await _dataSource.getOrderDetails(targetId);

      if (!mounted) return;
      setState(() {
        _order = orderData;
        _items = (detailsData['items'] as List?) ?? [];
        _isLoading = false;
      });

      final st = orderData['status']?.toString() ?? '';
      if (st == 'delivered' || st == 'cancelled') {
        _pollTimer?.cancel();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (!silent) {
          _error = 'Не удалось загрузить статус заказа';
        }
      });
    }
  }

  Future<void> _cancelOrder() async {
    final targetId = _activeOrderId;
    if (targetId == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Отменить заказ?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Заказ ещё не передан курьеру, поэтому его можно отменить бесплатно.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Нет, оставить'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: WoltColors.statusOffText,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Отменить заказ'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _isCancelling = true);
    try {
      await _dataSource.cancelOrder(targetId);
      await _loadOrderData();
    } catch (e) {
      if (mounted) {
        showWoltErrorToast(context, e);
      }
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  int _stepIndex(String status) {
    switch (status) {
      case 'created':
      case 'confirmed':
        return 0;
      case 'assembling':
        return 1;
      case 'ready':
      case 'courier_assigned':
        return 2;
      case 'delivering':
        return 3;
      case 'delivered':
        return 4;
      default:
        return 0;
    }
  }

  String _headline(String status) {
    switch (status) {
      case 'created':
      case 'confirmed':
        return 'Заказ принят даркстором';
      case 'assembling':
        return 'Собираем ваш пакет';
      case 'ready':
      case 'courier_assigned':
        return 'Пакет собран, ждём курьера';
      case 'delivering':
        return 'Курьер уже везёт заказ';
      case 'delivered':
        return 'Заказ успешно доставлен!';
      case 'cancelled':
        return 'Заказ отменён';
      default:
        return 'Обработка заказа';
    }
  }

  String _etaBadge(String status) {
    switch (status) {
      case 'delivered':
        return 'Готово';
      case 'cancelled':
        return 'Отмена';
      case 'delivering':
        return '~7 мин';
      case 'ready':
      case 'courier_assigned':
        return '~11 мин';
      case 'assembling':
        return '~14 мин';
      default:
        return '~18 мин';
    }
  }

  String _etaSubtext(String status) {
    switch (status) {
      case 'delivered':
        return 'Спасибо, что выбираете Северокат!';
      case 'cancelled':
        return 'Средства и резерв товаров возвращены';
      case 'delivering':
        return 'Курьер уже в пути к вашему подъезду';
      case 'ready':
      case 'courier_assigned':
        return 'Пакет опломбирован и передаётся курьеру';
      case 'assembling':
        return 'Проверяем сроки годности и упаковку';
      default:
        return 'Передаём список товаров на сборку';
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawId = _activeOrderId ?? '';
    final shortNumber = rawId.length >= 6
        ? 'DF-${rawId.substring(0, 6).toUpperCase()}'
        : 'Заказ';
    final status = _order?['status']?.toString() ?? 'confirmed';
    final isCancelled = status == 'cancelled';
    final isDelivered = status == 'delivered';
    final canCancel = status == 'created' ||
        status == 'confirmed' ||
        status == 'assembling' ||
        status == 'ready';
    final step = _stepIndex(status);

    final address = _order?['delivery_address']?.toString() ?? '';
    final comment = _order?['delivery_comment']?.toString() ?? '';
    final totalAmount = (_order?['total_amount'] as num?)?.toDouble() ?? 0.0;

    return Scaffold(
      backgroundColor: WoltColors.background,
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(
          shortNumber,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: WoltColors.primary),
            onPressed: () {
              HapticFeedback.lightImpact();
              _loadOrderData();
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: const BoxDecoration(
                            color: WoltColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.delivery_dining_outlined,
                            size: 52,
                            color: WoltColors.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.textMain,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Оформите заказ в каталоге — здесь появится карта и пошаговый прогресс доставки',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: WoltColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text(
                            'Перейти в каталог',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadOrderData(),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Главная карточка статуса Wolt с живым таймером ETA
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isCancelled
                                ? [
                                    WoltColors.statusOffText,
                                    const Color(0xFF991B1B),
                                  ]
                                : isDelivered
                                    ? [
                                        WoltColors.statusReadyText,
                                        const Color(0xFF0F6B3D),
                                      ]
                                    : [
                                        WoltColors.primary,
                                        const Color(0xFF007BB5),
                                      ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(
                                    isCancelled
                                        ? Icons.cancel_outlined
                                        : isDelivered
                                            ? Icons.check_circle_outline
                                            : Icons.delivery_dining_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const Spacer(),
                                // Крупный бейдж оставшегося времени (как в Wolt)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    _etaBadge(status),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: isCancelled
                                          ? WoltColors.statusOffText
                                          : (isDelivered
                                              ? WoltColors.statusReadyText
                                              : WoltColors.primary),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _headline(status),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _etaSubtext(status),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                            if (!isCancelled) ...[
                              const SizedBox(height: 16),
                              // Четырёхсегментная шкала прогресса Wolt
                              Row(
                                children: List.generate(4, (idx) {
                                  final isDone = isDelivered || step >= idx;
                                  return Expanded(
                                    child: Container(
                                      height: 5,
                                      margin: EdgeInsets.only(
                                        right: idx == 3 ? 0 : 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDone
                                            ? Colors.white
                                            : Colors.white
                                                .withValues(alpha: 0.28),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (!isCancelled)
                        TrackingStepper(
                          currentStep: step,
                          isDelivered: isDelivered,
                        ),
                      const SizedBox(height: 16),
// Карточка адреса доставки
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: WoltColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: WoltColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Адрес доставки',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  color: WoltColors.primary,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    address,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (comment.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.only(left: 28),
                                child: Text(
                                  comment,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: WoltColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
// Состав заказа с бейджами количества Wolt
                      if (_items.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: WoltColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: WoltColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Состав заказа',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ..._items.map(
                                (it) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 26,
                                        height: 26,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: WoltColors.primaryLight,
                                          borderRadius:
                                              BorderRadius.circular(7),
                                        ),
                                        child: Text(
                                          '${it['quantity']}×',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: WoltColors.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          '${it['product_name']}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        ((it['total_price'] as num?) ?? 0)
                                            .toRub(),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const Divider(
                                height: 20,
                                color: WoltColors.border,
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Оплачено онлайн',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    totalAmount.toRub(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: WoltColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      if (isDelivered) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: WoltColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () => Navigator.popUntil(
                              context,
                              (route) => route.isFirst,
                            ),
                            child: const Text(
                              'Вернуться в меню',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (canCancel) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: WoltColors.statusOffText,
                              side: const BorderSide(
                                color: WoltColors.statusOffText,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _isCancelling ? null : _cancelOrder,
                            icon: const Icon(Icons.close),
                            label: Text(
                              _isCancelling ? 'Отменяем...' : 'Отменить заказ',
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }
}
