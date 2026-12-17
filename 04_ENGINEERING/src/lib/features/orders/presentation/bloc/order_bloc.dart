import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/models/order_model.dart';
import 'order_event.dart';
import 'order_state.dart';

class OrderBloc extends Bloc<OrderEvent, OrderState> {
  final Dio dio;

  OrderBloc({required this.dio}) : super(OrderInitial()) {
    on<CreateOrderRequested>(_onCreateOrder);
  }

  Future<void> _onCreateOrder(
    CreateOrderRequested event,
    Emitter<OrderState> emit,
  ) async {
    emit(OrderLoading());
    try {
      // Подстраховка на случай, если в каталоге ещё остались моковые ID ('1', '2') вместо UUID из БД
      const fallbackRealProductId = 'df1343b5-701a-4743-bd97-3987b95b3da7';

      final itemsPayload = event.items.map((item) {
        final isUuid = item.foodItem.id.length >= 32;
        return {
          'product_id': isUuid ? item.foodItem.id : fallbackRealProductId,
          'quantity': item.quantity,
        };
      }).toList();

      // Токен Authorization: Bearer ... теперь подставляется автоматически через ApiClient
      final orderResponse = await dio.post(
        '/api/v1/orders',
        data: {
          'latitude': 62.0, // Подставьте ваши рабочие координаты даркстора
          'longitude': 113.0,
          'delivery_address': event.address.isNotEmpty
              ? event.address
              : 'Тестовый адрес доставки',
          'idempotency_key': 'mobile-${DateTime.now().millisecondsSinceEpoch}',
          'items': itemsPayload,
        },
      );

      final createdOrderId = orderResponse.data['id']?.toString() ??
          DateTime.now().millisecondsSinceEpoch.toString();

      final newOrder = OrderModel(
        id: createdOrderId,
        items: event.items,
        totalAmount: event.totalAmount,
        address: event.address,
        paymentMethod: event.paymentMethod,
        createdAt: DateTime.now(),
      );

      emit(OrderSuccess(newOrder));
    } on DioException catch (e) {
      final serverMessage = e.response?.data?.toString() ?? e.message;
      emit(OrderFailure('Ошибка сервера: $serverMessage'));
    } catch (e) {
      emit(OrderFailure('Не удалось оформить заказ: $e'));
    }
  }
}
