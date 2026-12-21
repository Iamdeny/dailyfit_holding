import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../domain/models/order_model.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';
import '../bloc/order_state.dart';
import 'order_tracking_page.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _addressController = TextEditingController();
  final _commentController = TextEditingController();
  PaymentMethod _selectedPayment = PaymentMethod.sbp;
  bool _isResolvingLocation = false;

  @override
  void dispose() {
    _addressController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitOrder(
    BuildContext context,
    CartState cartState,
  ) async {
    final address = _addressController.text.trim();
    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Укажите улицу и номер дома'),
        ),
      );
      return;
    }

    setState(() {
      _isResolvingLocation = true;
    });

    final orderBloc = context.read<OrderBloc>();

    // Резервные координаты г. Мирный на случай, если GPS в помещении/браузере недоступен
    double lat = 62.5477;
    double lon = 113.9809;

    try {
      final position = await getIt<LocationService>()
          .getCurrentPosition()
          .timeout(const Duration(seconds: 4));
      lat = position.latitude;
      lon = position.longitude;
    } catch (_) {
      // Используем координаты Мирного по умолчанию
    }

    if (!mounted) return;
    setState(() {
      _isResolvingLocation = false;
    });

    orderBloc.add(
      CreateOrderRequested(
        items: cartState.items,
        totalAmount: cartState.totalAmount,
        address: address,
        deliveryComment: _commentController.text.trim(),
        paymentMethod: _selectedPayment,
        latitude: lat,
        longitude: lon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<OrderBloc>(),
      child: Scaffold(
        backgroundColor: WoltColors.background,
        appBar: AppBar(
          backgroundColor: WoltColors.surface,
          surfaceTintColor: Colors.transparent,
          title: const Text(
            'Оформление заказа',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: BlocConsumer<OrderBloc, OrderState>(
          listener: (context, state) {
            if (state is OrderStockConflict) {
              showModalBottomSheet(
                context: context,
                backgroundColor: WoltColors.surface,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (ctx) => Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Некоторые товары закончились',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Пока вы оформляли заказ, остатки на складе изменились:',
                        style: TextStyle(
                            fontSize: 13, color: WoltColors.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      ...state.conflicts.map((c) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline,
                                    color: WoltColors.statusOffText, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    c.availableQty <= 0
                                        ? '${c.productName} — закончился (уберём из корзины)'
                                        : '${c.productName} — осталось ${c.availableQty} шт. из ${c.requestedQty}',
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              ],
                            ),
                          )),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: WoltColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            final cartBloc = context.read<CartBloc>();
                            for (final c in state.conflicts) {
                              cartBloc.add(
                                UpdateQuantity(c.productId, c.availableQty),
                              );
                            }
                            Navigator.pop(ctx);
                            if (cartBloc.state.items.isEmpty) {
                              Navigator.pop(context);
                            }
                          },
                          child: const Text(
                            'Обновить корзину',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (state is OrderSuccess) {
              context.read<CartBloc>().add(ClearCart());

              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(
                  builder: (_) => OrderTrackingPage(orderId: state.order.id),
                ),
                (route) => route.isFirst,
              );
            }

            if (state is OrderFailure) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: WoltColors.statusOffText,
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is OrderLoading || _isResolvingLocation) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            return BlocBuilder<CartBloc, CartState>(
              builder: (context, cartState) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _addressController,
                              decoration: InputDecoration(
                                labelText: 'Улица, дом, квартира',
                                hintText:
                                    'Например: г. Мирный, ул. Тихонова, 7',
                                prefixIcon:
                                    const Icon(Icons.location_on_outlined),
                                filled: true,
                                fillColor: WoltColors.background,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _commentController,
                              decoration: InputDecoration(
                                labelText: 'Подъезд, этаж, домофон',
                                hintText:
                                    'Например: 2 подъезд, 4 этаж, код 42К',
                                prefixIcon:
                                    const Icon(Icons.door_front_door_outlined),
                                filled: true,
                                fillColor: WoltColors.background,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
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
                              'Способ оплаты',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            RadioGroup<PaymentMethod>(
                              groupValue: _selectedPayment,
                              onChanged: (PaymentMethod? value) {
                                if (value != null) {
                                  setState(() {
                                    _selectedPayment = value;
                                  });
                                }
                              },
                              child: const Column(
                                children: [
                                  RadioListTile<PaymentMethod>(
                                    contentPadding: EdgeInsets.zero,
                                    activeColor: WoltColors.primary,
                                    title: Text(
                                      'СБП (Система быстрых платежей)',
                                    ),
                                    value: PaymentMethod.sbp,
                                  ),
                                  RadioListTile<PaymentMethod>(
                                    contentPadding: EdgeInsets.zero,
                                    activeColor: WoltColors.primary,
                                    title: Text(
                                      'Картой при получении',
                                    ),
                                    value: PaymentMethod.card,
                                  ),
                                  RadioListTile<PaymentMethod>(
                                    contentPadding: EdgeInsets.zero,
                                    activeColor: WoltColors.primary,
                                    title: Text(
                                      'Наличными',
                                    ),
                                    value: PaymentMethod.cash,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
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
                          onPressed: () => _submitOrder(context, cartState),
                          child: Text(
                            'Заказать и оплатить ${cartState.totalAmount.toInt()} ₽',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
