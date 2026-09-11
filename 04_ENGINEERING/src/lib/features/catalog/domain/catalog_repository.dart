import 'models/food_item.dart';

abstract class CatalogRepository {
  Future<List<FoodItem>> getFoodItems();
  Future<List<FoodItem>> getFoodItemsByCategory(String category);
}
