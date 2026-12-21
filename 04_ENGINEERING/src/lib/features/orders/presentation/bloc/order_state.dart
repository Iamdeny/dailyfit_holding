import '../../data/datasources/order_remote_data_source.dart';
import '../../domain/models/order_model.dart';

abstract class OrderState {}

class OrderInitial extends OrderState {}

class OrderLoading extends OrderState {}

class OrderSuccess extends OrderState {
  final OrderModel order;
  OrderSuccess(this.order);
}

class OrderStockConflict extends OrderState {
  final List<StockConflict> conflicts;
  OrderStockConflict(this.conflicts);
}

class OrderFailure extends OrderState {
  final String message;
  OrderFailure(this.message);
}
