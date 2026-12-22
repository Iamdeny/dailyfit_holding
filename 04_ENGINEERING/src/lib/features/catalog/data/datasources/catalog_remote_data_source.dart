import 'package:dio/dio.dart';

import '../../../../core/di/injection.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../models/product_dto.dart';

class StoreUnavailableException implements Exception {
  final String reason; // 'closed', 'paused', 'out_of_zone'
  final String storeName;
  final String openTime;
  final String closeTime;

  const StoreUnavailableException({
    required this.reason,
    this.storeName = '',
    this.openTime = '',
    this.closeTime = '',
  });

  String get title {
    switch (reason) {
      case 'closed':
        return 'Даркстор сейчас закрыт';
      case 'paused':
        return 'Приём заказов временно на паузе';
      default:
        return 'Доставка по этому адресу недоступна';
    }
  }

  String get description {
    switch (reason) {
      case 'closed':
        final schedule = (openTime.isNotEmpty && closeTime.isNotEmpty)
            ? 'График работы: с $openTime до $closeTime. '
            : '';
        return '${schedule}Мы откроемся в ${openTime.isNotEmpty ? openTime : "08:00"} и сразу примем ваш заказ.';
      case 'paused':
        return 'Склад временно приостановил приём новых заказов из-за высокой нагрузки. Попробуйте обновить страницу через несколько минут.';
      default:
        return 'К сожалению, ваш адрес находится за пределами радиуса доставки наших дарксторов. Попробуйте выбрать другой адрес.';
    }
  }

  @override
  String toString() => title;
}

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

    try {
      final response = await dio.get(
        '/api/v1/catalog',
        queryParameters: {
          'lat': lat,
          'lon': lon,
          if (resolvedStoreId.isNotEmpty) 'dark_store_id': resolvedStoreId,
          if (categoryId != null) 'category_id': categoryId,
          '_t': DateTime.now().millisecondsSinceEpoch,
        },
        options: Options(
          headers: {'Cache-Control': 'no-cache', 'Pragma': 'no-cache'},
        ),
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
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        final body = e.response?.data;
        if (body is Map) {
          throw StoreUnavailableException(
            reason: body['reason']?.toString() ?? 'closed',
            storeName: body['store_name']?.toString() ?? '',
            openTime: body['open_time']?.toString() ?? '',
            closeTime: body['close_time']?.toString() ?? '',
          );
        }
        throw const StoreUnavailableException(reason: 'closed');
      }
      rethrow;
    }
  }
}
