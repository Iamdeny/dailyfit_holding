import '../../domain/models/food_item.dart';

abstract class CatalogEvent {}

class LoadCatalogRequested extends CatalogEvent {}

class FilterCatalogByCategoryRequested extends CatalogEvent {
  final String category;
  FilterCatalogByCategoryRequested(this.category);
}