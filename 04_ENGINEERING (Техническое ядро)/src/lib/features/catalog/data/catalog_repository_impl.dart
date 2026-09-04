import '../domain/catalog_repository.dart';
import '../domain/models/food_item.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  final List<FoodItem> _mockItems = const [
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
    await Future.delayed(const Duration(milliseconds: 500)); // Имитация сети
    return _mockItems;
  }

  @override
  Future<List<FoodItem>> getFoodItemsByCategory(String category) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _mockItems.where((item) => item.category == category).toList();
  }
}
