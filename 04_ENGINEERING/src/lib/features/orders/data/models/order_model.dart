import '../../../cart/domain/models/cart_item.dart';

enum PaymentMethod { cash, card, sbp }

class OrderModel {
  final String id;
  final List<CartItem> items;
  final double totalAmount;
  final String address;
  final PaymentMethod paymentMethod;
  final DateTime createdAt;
  final String paymentStatus;
  final String paymentUrl;

  const OrderModel({
    required this.id,
    required this.items,
    required this.totalAmount,
    required this.address,
    required this.paymentMethod,
    required this.createdAt,
    this.paymentStatus = 'pending',
    this.paymentUrl = '',
  });
}
