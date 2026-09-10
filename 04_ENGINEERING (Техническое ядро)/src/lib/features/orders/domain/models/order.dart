import 'package:dailyfood/features/catalog/domain/models/food_item.dart';

enum OrderStatus { created, preparing, inDelivery, delivered, cancelled }

class Order {
  final String id;
  final List<FoodItem> items;
  final double totalPrice;
  final String deliveryAddress;
  final OrderStatus status;
  final DateTime createdAt;

  const Order({
    required this.id,
    required this.items,
    required this.totalPrice,
    required this.deliveryAddress,
    required this.status,
    required this.createdAt,
  });
}
