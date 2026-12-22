abstract class CatalogEvent {}

class LoadCatalogRequested extends CatalogEvent {}

class FilterCatalogByCategoryRequested extends CatalogEvent {
  final String category;
  FilterCatalogByCategoryRequested(this.category);
}

class SilentRefreshCatalogRequested extends CatalogEvent {}
