import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/datasources/order_remote_data_source.dart';
import '../../data/models/order_model.dart';
import 'order_event.dart';
import 'order_state.dart';

class OrderBloc extends Bloc<OrderEvent, OrderState> {
  final OrderRemoteDataSource dataSource;

  OrderBloc({required Dio dio})
      : dataSource = OrderRemoteDataSource(dio),
        super(OrderInitial()) {
    on<CreateOrderRequested>(_onCreateOrder);
  }

  Future<void> _onCreateOrder(
    CreateOrderRequested event,
    Emitter<OrderState> emit,
  ) async {
    emit(OrderLoading());
    try {
      final checkPayload = event.items.map((item) {
        return {
          'product_id': item.foodItem.id,
          'product_name': item.foodItem.name,
          'quantity': item.quantity,
        };
      }).toList();

      final conflicts = await dataSource.validateCartStock(
        latitude: event.latitude,
        longitude: event.longitude,
        cartItems: checkPayload,
      );

      if (conflicts.isNotEmpty) {
        emit(OrderStockConflict(conflicts));
        return;
      }

      final itemsPayload = event.items.map((item) {
        return {
          'product_id': item.foodItem.id,
          'quantity': item.quantity,
        };
      }).toList();

      final created = await dataSource.createOrder(
        latitude: event.latitude,
        longitude: event.longitude,
        address: event.address,
        deliveryComment: event.deliveryComment,
        items: itemsPayload,
      );

      final createdOrderId = created['id']?.toString() ?? '';
      final newOrder = OrderModel(
        id: createdOrderId.isNotEmpty
            ? createdOrderId
            : DateTime.now().millisecondsSinceEpoch.toString(),
        items: event.items,
        totalAmount:
            (created['total_amount'] as num?)?.toDouble() ?? event.totalAmount,
        address: event.address,
        paymentMethod: event.paymentMethod,
        createdAt: DateTime.now(),
        paymentStatus: created['payment_status']?.toString() ?? 'pending',
        paymentUrl: created['payment_url']?.toString() ?? '',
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
