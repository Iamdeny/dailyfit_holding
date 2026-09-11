// lib/features/catalog/data/datasources/catalog_remote_data_source.dart
import 'package:dio/dio.dart';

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
    final response = await dio.get(
      '/api/v1/catalog',
      queryParameters: {
        'dark_store_id': darkStoreId,
        if (categoryId != null) 'category_id': categoryId,
      },
    );

    final List items = response.data['products'];
    return items.map((json) => ProductDto.fromJson(json)).toList();
  }
}
