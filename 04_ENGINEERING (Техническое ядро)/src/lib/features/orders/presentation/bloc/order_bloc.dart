import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/models/order_model.dart';
import 'order_event.dart';
import 'order_state.dart';

class OrderBloc extends Bloc<OrderEvent, OrderState> {
  OrderBloc() : super(OrderInitial()) {
    on<CreateOrderRequested>(_onCreateOrder);
  }

  Future<void> _onCreateOrder(
    CreateOrderRequested event,
    Emitter<OrderState> emit,
  ) async {
    emit(OrderLoading());
    try {
      await Future.delayed(
          const Duration(seconds: 2)); // Имитация запроса к API

      final newOrder = OrderModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        items: event.items,
        totalAmount: event.totalAmount,
        address: event.address,
        paymentMethod: event.paymentMethod,
        createdAt: DateTime.now(),
      );

      emit(OrderSuccess(newOrder));
    } catch (e) {
      emit(OrderFailure('Не удалось оформить заказ'));
    }
  }
}
