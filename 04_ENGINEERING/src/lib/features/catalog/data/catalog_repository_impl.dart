import '../domain/catalog_repository.dart';
import '../domain/models/food_item.dart';
import 'datasources/catalog_remote_data_source.dart';
import 'models/product_dto.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  final CatalogRemoteDataSource remoteDataSource;

  CatalogRepositoryImpl({required this.remoteDataSource});

  // Мок-данные используются как fallback на случай, если бэкенд недоступен
  static const List<FoodItem> _mockItems = [
    FoodItem(
      id: '1',
      name: 'Пицца Маргарита',
      description: 'Сочные томаты, моцарелла и свежий базилик',
      price: 590.0,
      imageUrl: 'https://images.unsplash.com/photo-1574071318508-1cdbab80d002',
      category: 'Пицца',
    ),
    FoodItem(
      id: '2',
      name: 'Бургер Чизбургер',
      description: 'Говяжья котлета, сыр чеддер, соленые огурчики и соус',
      price: 450.0,
      imageUrl: 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd',
      category: 'Бургеры',
    ),
    FoodItem(
      id: '3',
      name: 'Поке с лососем',
      description: 'Свежий лосось, рис, авокадо, бобы эдамаме и соус понзу',
      price: 680.0,
      imageUrl: 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c',
      category: 'Боулы',
    ),
  ];

  @override
  Future<List<FoodItem>> getFoodItems() async {
    try {
      final dtos =
          await remoteDataSource.getCatalog(darkStoreId: 'ds_darkstore_123');
      if (dtos.isEmpty) return _mockItems;
      return dtos.map(_mapDtoToEntity).toList();
    } catch (_) {
      // Если бэкенд не запущен или вернет ошибку, отдаем моки без падения UI
      return _mockItems;
    }
  }

  @override
  Future<List<FoodItem>> getFoodItemsByCategory(String category) async {
    try {
      final dtos = await remoteDataSource.getCatalog(
        darkStoreId: 'ds_darkstore_123',
        categoryId: category,
      );
      if (dtos.isEmpty) {
        return _mockItems.where((item) => item.category == category).toList();
      }
      return dtos.map(_mapDtoToEntity).toList();
    } catch (_) {
      return _mockItems.where((item) => item.category == category).toList();
    }
  }

  /// Маппер DTO -> Domain Entity
  FoodItem _mapDtoToEntity(ProductDto dto) {
    return FoodItem(
      id: dto.id,
      name: dto.name,
      description: '', // Go API вернет описание по запросу детализации
      price: dto.price,
      imageUrl: dto.imageUrl ?? '',
      category: 'Все',
    );
  }
}
