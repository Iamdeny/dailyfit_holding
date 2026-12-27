import '../../../catalog/domain/models/food_item.dart';

abstract class CartEvent {}

class LoadSavedCart extends CartEvent {}

class AddFoodToCart extends CartEvent {
  final FoodItem foodItem;
  AddFoodToCart(this.foodItem);
}

class RemoveFoodFromCart extends CartEvent {
  final String foodId;
  RemoveFoodFromCart(this.foodId);
}

class UpdateQuantity extends CartEvent {
  final String foodId;
  final int quantity;
  UpdateQuantity(this.foodId, this.quantity);
}

class ClearCart extends CartEvent {}

class SyncCartStock extends CartEvent {
  final List<FoodItem> freshCatalog;
  SyncCartStock(this.freshCatalog);
}
