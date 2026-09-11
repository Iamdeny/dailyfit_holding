import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/usecases/get_catalog_by_category.dart';
import '../../domain/usecases/load_catalog.dart';
import 'catalog_event.dart';
import 'catalog_state.dart';

class CatalogBloc extends Bloc<CatalogEvent, CatalogState> {
  final LoadCatalog loadCatalog;
  final GetCatalogByCategory getCatalogByCategory;

  CatalogBloc({
    required this.loadCatalog,
    required this.getCatalogByCategory,
  }) : super(CatalogInitial()) {
    on<LoadCatalogRequested>(_onLoadCatalog);
    on<FilterCatalogByCategoryRequested>(_onFilterByCategory);
  }

  Future<void> _onLoadCatalog(
    LoadCatalogRequested event,
    Emitter<CatalogState> emit,
  ) async {
    emit(CatalogLoading());

    try {
      final items = await loadCatalog();

      emit(
        CatalogLoaded(
          items: items,
        ),
      );
    } catch (e) {
      emit(
        CatalogError(
          e.toString(),
        ),
      );
    }
  }

  Future<void> _onFilterByCategory(
    FilterCatalogByCategoryRequested event,
    Emitter<CatalogState> emit,
  ) async {
    emit(CatalogLoading());

    try {
      final items = await getCatalogByCategory(
        event.category,
      );

      emit(
        CatalogLoaded(
          items: items,
          selectedCategory: event.category,
        ),
      );
    } catch (e) {
      emit(
        CatalogError(
          e.toString(),
        ),
      );
    }
  }
}
