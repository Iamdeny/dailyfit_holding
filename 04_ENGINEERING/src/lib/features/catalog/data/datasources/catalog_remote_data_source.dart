import 'package:dio/dio.dart';

import '../../../../core/di/injection.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../models/product_dto.dart';

abstract class CatalogRemoteDataSource {
  Future<List<ProductDto>> getCatalog({
    required String darkStoreId,
    String? categoryId,
  });
}

class CatalogRemoteDataSourceImpl implements CatalogRemoteDataSource {
  final Dio dio;

  CatalogRemoteDataSourceImpl(this.dio);

  @override
  Future<List<ProductDto>> getCatalog({
    required String darkStoreId,
    String? categoryId,
  }) async {
    double lat = 62.5477;
    double lon = 113.9809;
    String resolvedStoreId = darkStoreId;

    if (getIt.isRegistered<DarkStoreBloc>()) {
      final dsState = getIt<DarkStoreBloc>().state;
      if (dsState is DarkStoreLoaded) {
        resolvedStoreId = dsState.darkStore.id;
        lat = dsState.activeAddress?.latitude ?? dsState.darkStore.latitude;
        lon = dsState.activeAddress?.longitude ?? dsState.darkStore.longitude;
      } else if (dsState is DarkStoreError && dsState.activeAddress != null) {
        lat = dsState.activeAddress!.latitude;
        lon = dsState.activeAddress!.longitude;
      }
    }

    final response = await dio.get(
      '/api/v1/catalog',
      queryParameters: {
        'lat': lat,
        'lon': lon,
        if (resolvedStoreId.isNotEmpty && resolvedStoreId != 'ds_darkstore_123')
          'dark_store_id': resolvedStoreId,
        if (categoryId != null) 'category_id': categoryId,
      },
    );

    final data = response.data;
    final List items = data is List
        ? data
        : (data is Map
            ? (data['products'] ?? data['items'] ?? const [])
            : const []);

    return items
        .map((json) => ProductDto.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }
}
