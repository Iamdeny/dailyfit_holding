import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/location_service.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../domain/models/order_model.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';
import '../bloc/order_state.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _addressController = TextEditingController();
  PaymentMethod _selectedPayment = PaymentMethod.sbp;
  bool _isResolvingLocation = false;

  @override
  void dispose() {
    _addressController.dispose();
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
          content: Text('Укажите адрес доставки'),
        ),
      );
      return;
    }

    setState(() {
      _isResolvingLocation = true;
    });

    final orderBloc = context.read<OrderBloc>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      final position = await getIt<LocationService>().getCurrentPosition();

      orderBloc.add(
        CreateOrderRequested(
          items: cartState.items,
          totalAmount: cartState.totalAmount,
          address: address,
          paymentMethod: _selectedPayment,
          latitude: position.latitude,
          longitude: position.longitude,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Не удалось определить геопозицию: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isResolvingLocation = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<OrderBloc>(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Оформление заказа'),
        ),
        body: BlocConsumer<OrderBloc, OrderState>(
          listener: (context, state) {
            if (state is OrderSuccess) {
              context.read<CartBloc>().add(
                    ClearCart(),
                  );

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Заказ №${state.order.id} успешно создан!'),
                ),
              );

              Navigator.popUntil(context, (route) => route.isFirst);
            }

            if (state is OrderFailure) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.red,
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
                      const Text(
                        'Адрес доставки',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          hintText: 'Улица, дом, квартира',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Способ оплаты',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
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
                              title: Text(
                                'СБП (Система быстрых платежей)',
                              ),
                              value: PaymentMethod.sbp,
                            ),
                            RadioListTile<PaymentMethod>(
                              title: Text(
                                'Картой при получении',
                              ),
                              value: PaymentMethod.card,
                            ),
                            RadioListTile<PaymentMethod>(
                              title: Text(
                                'Наличными',
                              ),
                              value: PaymentMethod.cash,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orangeAccent,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _submitOrder(context, cartState),
                          child: Text(
                            'Оплатить '
                            '${cartState.totalAmount.toInt()} ₽',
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
