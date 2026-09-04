import '../../domain/models/order_model.dart';

abstract class OrderState {}

class OrderInitial extends OrderState {}

class OrderLoading extends OrderState {}

class OrderSuccess extends OrderState {
  final OrderModel order;
  OrderSuccess(this.order);
}

class OrderFailure extends OrderState {
  final String message;
  OrderFailure(this.message);
}
