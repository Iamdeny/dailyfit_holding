import '../catalog_repository.dart';
import '../models/food_item.dart';

class GetCatalogByCategory {
  final CatalogRepository repository;

  const GetCatalogByCategory(this.repository);

  Future<List<FoodItem>> call(String category) {
    return repository.getFoodItemsByCategory(category);
  }
}
