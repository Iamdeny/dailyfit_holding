import '../../domain/models/food_item.dart';

abstract class CatalogState {}

class CatalogInitial extends CatalogState {}

class CatalogLoading extends CatalogState {}

class CatalogLoaded extends CatalogState {
  final List<FoodItem> items;
  final String? selectedCategory;

  CatalogLoaded({required this.items, this.selectedCategory});
}

class CatalogError extends CatalogState {
  final String message;
  CatalogError(this.message);
}
