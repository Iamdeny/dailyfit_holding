import '../domain/catalog_repository.dart';
import '../domain/models/food_item.dart';
import 'datasources/catalog_remote_data_source.dart';
import 'models/product_dto.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  final CatalogRemoteDataSource remoteDataSource;

  CatalogRepositoryImpl({required this.remoteDataSource});

  @override
  Future<List<FoodItem>> getFoodItems() async {
    final dtos =
        await remoteDataSource.getCatalog(darkStoreId: 'ds_darkstore_123');
    return dtos.map(_mapDtoToEntity).toList();
  }

  @override
  Future<List<FoodItem>> getFoodItemsByCategory(String category) async {
    final dtos = await remoteDataSource.getCatalog(
      darkStoreId: 'ds_darkstore_123',
      categoryId: category,
    );
    return dtos.map(_mapDtoToEntity).toList();
  }

  FoodItem _mapDtoToEntity(ProductDto dto) {
    return FoodItem(
      id: dto.id,
      name: dto.name,
      description: dto.description,
      price: dto.price,
      imageUrl: dto.imageUrl ?? '',
      category: dto.category.isNotEmpty ? dto.category : 'Продукты',
      availableQuantity: dto.availableQuantity,
      isAvailable: dto.isAvailable,
    );
  }
}
