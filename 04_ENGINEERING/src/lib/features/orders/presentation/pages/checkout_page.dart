import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../domain/models/order_model.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';
import '../bloc/order_state.dart';
import 'order_tracking_page.dart';
import 'package:flutter/services.dart';

class CheckoutPage extends StatefulWidget {
  final String initialPickerNote;
  const CheckoutPage({super.key, this.initialPickerNote = ''});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _streetController = TextEditingController();
  final _aptController = TextEditingController();
  final _entranceController = TextEditingController();
  final _floorController = TextEditingController();
  final _intercomController = TextEditingController();
  final _noteController = TextEditingController();

  PaymentMethod _selectedPayment = PaymentMethod.sbp;
  bool _isResolvingLocation = false;
  double? _savedLat;
  double? _savedLon;

  @override
  void initState() {
    super.initState();
    final dsState = context.read<DarkStoreBloc>().state;
    if (dsState is DarkStoreLoaded && dsState.activeAddress != null) {
      final a = dsState.activeAddress!;
      _streetController.text = a.streetHouse;
      _aptController.text = a.apartment;
      _entranceController.text = a.entrance;
      _floorController.text = a.floor;
      _intercomController.text = a.intercom;
      _noteController.text = a.courierNote;
      _savedLat = a.latitude;
      _savedLon = a.longitude;
    }
  }

  @override
  void dispose() {
    _streetController.dispose();
    _aptController.dispose();
    _entranceController.dispose();
    _floorController.dispose();
    _intercomController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _composeAddress() {
    final street = _streetController.text.trim();
    final apt = _aptController.text.trim();
    if (apt.isEmpty) return street;
    return '$street, кв. $apt';
  }

  String _composeComment() {
    final parts = <String>[];
    if (_entranceController.text.trim().isNotEmpty) {
      parts.add('${_entranceController.text.trim()} подъезд');
    }
    if (_floorController.text.trim().isNotEmpty) {
      parts.add('${_floorController.text.trim()} этаж');
    }
    if (_intercomController.text.trim().isNotEmpty) {
      parts.add('домофон ${_intercomController.text.trim()}');
    }
    if (_noteController.text.trim().isNotEmpty) {
      parts.add(_noteController.text.trim());
    }
    return parts.join(', ');
  }

  InputDecoration _cellDecoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: WoltColors.background,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  Future<void> _submitOrder(
    BuildContext context,
    CartState cartState,
  ) async {
    if (_streetController.text.trim().isEmpty) {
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

    double lat = _savedLat ?? 62.5477;
    double lon = _savedLon ?? 113.9809;

    if (_savedLat == null || _savedLon == null) {
      try {
        final position = await getIt<LocationService>()
            .getCurrentPosition()
            .timeout(const Duration(seconds: 4));
        lat = position.latitude;
        lon = position.longitude;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _isResolvingLocation = false;
    });

    orderBloc.add(
      CreateOrderRequested(
        items: cartState.items,
        totalAmount: cartState.totalAmount,
        address: _composeAddress(),
        deliveryComment: _composeComment(),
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

            if (state is OrderStockConflict) {
              Navigator.pop(context, state.conflicts);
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
                              controller: _streetController,
                              decoration: InputDecoration(
                                labelText: 'Улица и номер дома',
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
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _aptController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly
                                    ],
                                    decoration: _cellDecoration('Кв./офис'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _entranceController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly
                                    ],
                                    decoration: _cellDecoration('Подъезд'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _floorController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly
                                    ],
                                    decoration: _cellDecoration('Этаж'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _intercomController,
                                    decoration: _cellDecoration('Домофон'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _noteController,
                              decoration: InputDecoration(
                                labelText: 'Комментарий курьеру',
                                hintText: 'Например: оставить у двери',
                                prefixIcon: const Icon(
                                    Icons.chat_bubble_outline,
                                    size: 18),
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
                            RadioGroup(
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
                                  RadioListTile(
                                    contentPadding: EdgeInsets.zero,
                                    activeColor: WoltColors.primary,
                                    title: Text(
                                      'СБП (Система быстрых платежей)',
                                    ),
                                    value: PaymentMethod.sbp,
                                  ),
                                  RadioListTile(
                                    contentPadding: EdgeInsets.zero,
                                    activeColor: WoltColors.primary,
                                    title: Text(
                                      'Картой при получении',
                                    ),
                                    value: PaymentMethod.card,
                                  ),
                                  RadioListTile(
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
