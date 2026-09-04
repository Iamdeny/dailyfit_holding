import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/catalog_repository.dart';
import 'catalog_event.dart';
import 'catalog_state.dart';

class CatalogBloc extends Bloc<CatalogEvent, CatalogState> {
  final CatalogRepository _catalogRepository;

  CatalogBloc(this._catalogRepository) : super(CatalogInitial()) {
    on<LoadCatalogRequested>(_onLoadCatalog);
    on<FilterCatalogByCategoryRequested>(_onFilterByCategory);
  }

  Future<void> _onLoadCatalog(
    LoadCatalogRequested event,
    Emitter<CatalogState> emit,
  ) async {
    emit(CatalogLoading());
    try {
      final items = await _catalogRepository.getFoodItems();
      emit(CatalogLoaded(items: items));
    } catch (e) {
      emit(CatalogError(e.toString()));
    }
  }

  Future<void> _onFilterByCategory(
    FilterCatalogByCategoryRequested event,
    Emitter<CatalogState> emit,
  ) async {
    emit(CatalogLoading());
    try {
      final items = await _catalogRepository.getFoodItemsByCategory(event.category);
      emit(CatalogLoaded(items: items, selectedCategory: event.category));
    } catch (e) {
      emit(CatalogError(e.toString()));
    }
  }
}