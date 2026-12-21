import '../../../cart/domain/models/cart_item.dart';
import '../../domain/models/order_model.dart';

abstract class OrderEvent {}

class CreateOrderRequested extends OrderEvent {
  final List<CartItem> items;
  final double totalAmount;
  final String address;
  final PaymentMethod paymentMethod;
  final double latitude;
  final double longitude;
  final String deliveryComment;

  CreateOrderRequested(
      {required this.items,
      required this.totalAmount,
      required this.address,
      required this.paymentMethod,
      required this.latitude,
      required this.longitude,
      this.deliveryComment = ''});
}
