import '../../../catalog/domain/models/food_item.dart';

class CartItem {
  final FoodItem foodItem;
  final int quantity;

  const CartItem({
    required this.foodItem,
    this.quantity = 1,
  });

  CartItem copyWith({int? quantity}) {
    return CartItem(
      foodItem: foodItem,
      quantity: quantity ?? this.quantity,
    );
  }

  double get totalPrice => foodItem.price * quantity;
}
