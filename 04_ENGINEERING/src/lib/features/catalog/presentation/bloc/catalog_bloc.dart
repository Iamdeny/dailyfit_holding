import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/datasources/catalog_remote_data_source.dart';
import '../../domain/usecases/get_catalog_by_category.dart';
import '../../domain/usecases/load_catalog.dart';
import 'catalog_event.dart';
import 'catalog_state.dart';

class CatalogBloc extends Bloc<CatalogEvent, CatalogState> {
  final LoadCatalog loadCatalog;
  final GetCatalogByCategory getCatalogByCategory;
  Timer? _autoRefreshTimer;

  CatalogBloc({
    required this.loadCatalog,
    required this.getCatalogByCategory,
  }) : super(CatalogInitial()) {
    on<LoadCatalogRequested>(_onLoadCatalog);
    on<FilterCatalogByCategoryRequested>(_onFilterByCategory);
    on<SilentRefreshCatalogRequested>(_onSilentRefresh);

    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!isClosed) {
        add(SilentRefreshCatalogRequested());
      }
    });
  }

  @override
  Future<void> close() {
    _autoRefreshTimer?.cancel();
    return super.close();
  }

  Future<void> _onLoadCatalog(
    LoadCatalogRequested event,
    Emitter<CatalogState> emit,
  ) async {
    emit(CatalogLoading());

    try {
      final items = await loadCatalog();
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
      final items = await getCatalogByCategory(event.category);
      emit(
        CatalogLoaded(
          items: items,
          selectedCategory: event.category,
        ),
      );
    } catch (e) {
      emit(CatalogError(e.toString()));
    }
  }

  Future<void> _onSilentRefresh(
    SilentRefreshCatalogRequested event,
    Emitter<CatalogState> emit,
  ) async {
    final currentState = state;
    final currentCategory =
        currentState is CatalogLoaded ? currentState.selectedCategory : 'Все';

    try {
      final items = await loadCatalog();
      debugPrint(
        '[LIVE_STOCK] Обновлено ${items.length} товаров. Первый: ${items.isNotEmpty ? "${items.first.name}=${items.first.availableQuantity}" : "пусто"}',
      );
      emit(
        CatalogLoaded(
          items: items,
          selectedCategory: currentCategory,
        ),
      );
    } on StoreUnavailableException catch (e) {
      debugPrint('[LIVE_STOCK] Склад закрыт: ${e.title}');
      emit(CatalogError(e.toString()));
    } catch (e) {
      debugPrint('[LIVE_STOCK] Ошибка тихого опроса: $e');
    }
  }
}
