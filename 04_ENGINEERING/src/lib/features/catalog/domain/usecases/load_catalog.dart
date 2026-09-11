import '../catalog_repository.dart';
import '../models/food_item.dart';

class LoadCatalog {
  final CatalogRepository repository;

  const LoadCatalog(this.repository);

  Future<List<FoodItem>> call() {
    return repository.getFoodItems();
  }
}
