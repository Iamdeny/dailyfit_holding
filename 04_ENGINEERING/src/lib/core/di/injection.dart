import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../../core/network/api_client.dart';
import '../../features/auth/data/auth_repository_impl.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/cart/presentation/bloc/cart_bloc.dart';
import '../../features/catalog/data/catalog_repository_impl.dart';
import '../../features/catalog/data/datasources/catalog_remote_data_source.dart';
import '../../features/catalog/domain/catalog_repository.dart';
import '../../features/catalog/domain/usecases/get_catalog_by_category.dart';
import '../../features/catalog/domain/usecases/load_catalog.dart';
import '../../features/catalog/presentation/bloc/catalog_bloc.dart';
import '../../features/dark_store/data/dark_store_repository.dart';
import '../../features/dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../features/orders/presentation/bloc/order_bloc.dart';
import '../services/live_tracking_service.dart';
import '../services/location_service.dart';
import '../../features/dark_store/presentation/bloc/dark_store_state.dart';
import '../../features/orders/data/datasources/order_remote_data_source.dart';
import '../../features/profile/presentation/bloc/profile_bloc.dart';

final getIt = GetIt.instance;

Future<void> initDependencies() async {
  // ---------------------------------------------------------------------------
  // Core & Network
  // ---------------------------------------------------------------------------
  getIt.registerSingleton<ApiClient>(
    ApiClient(
      baseUrl:
          'http://127.0.0.1:8080', // 10.0.2.2 для эмулятора Android (или local IP)
      getDarkStoreId: () {
        if (getIt.isRegistered<DarkStoreBloc>()) {
          final s = getIt<DarkStoreBloc>().state;
          if (s is DarkStoreLoaded) return s.darkStore.id;
        }
        return '';
      },
    ),
  );

  getIt.registerLazySingleton<Dio>(
    () => getIt<ApiClient>().dio,
  );

  // ---------------------------------------------------------------------------
  // Data Sources
  // ---------------------------------------------------------------------------
  getIt.registerLazySingleton<CatalogRemoteDataSource>(
    () => CatalogRemoteDataSourceImpl(getIt<Dio>()),
  );

  // ---------------------------------------------------------------------------
  // Auth
  // ---------------------------------------------------------------------------
  getIt.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(apiClient: getIt<ApiClient>()),
  );

  getIt.registerFactory<AuthBloc>(
    () => AuthBloc(getIt<AuthRepository>()),
  );

  // ---------------------------------------------------------------------------
  // Catalog
  // ---------------------------------------------------------------------------
  getIt.registerLazySingleton<CatalogRepository>(
    () => CatalogRepositoryImpl(
      remoteDataSource: getIt<CatalogRemoteDataSource>(),
    ),
  );

  getIt.registerLazySingleton<LoadCatalog>(
    () => LoadCatalog(getIt<CatalogRepository>()),
  );

  getIt.registerLazySingleton<GetCatalogByCategory>(
    () => GetCatalogByCategory(getIt<CatalogRepository>()),
  );

  getIt.registerFactory<CatalogBloc>(
    () => CatalogBloc(
      loadCatalog: getIt<LoadCatalog>(),
      getCatalogByCategory: getIt<GetCatalogByCategory>(),
    ),
  );

  // ---------------------------------------------------------------------------
  // Cart
  // ---------------------------------------------------------------------------
  getIt.registerLazySingleton<CartBloc>(
    () => CartBloc(),
  );

  // ---------------------------------------------------------------------------
  // Orders
  getIt.registerFactory<OrderBloc>(
    () => OrderBloc(dio: getIt<Dio>()),
  );

  // ---------------------------------------------------------------------------
  // Services
  // ---------------------------------------------------------------------------
  getIt.registerLazySingleton<LiveTrackingService>(
    () => LiveTrackingService(),
  );

  getIt.registerLazySingleton<LocationService>(
    () => LocationService(),
  );

  // ---------------------------------------------------------------------------
  // Dark Store
  // ---------------------------------------------------------------------------
  getIt.registerLazySingleton<DarkStoreRepository>(
    () => DarkStoreRepository(baseUrl: 'http://127.0.0.1:8080'),
  );

  getIt.registerLazySingleton<DarkStoreBloc>(
    () => DarkStoreBloc(
      locationService: getIt<LocationService>(),
      repository: getIt<DarkStoreRepository>(),
    ),
    dispose: (bloc) => bloc.close(),
  );

  // ---------------------------------------------------------------------------
  // Profile
  // ---------------------------------------------------------------------------
  getIt.registerLazySingleton<ProfileBloc>(
    () => ProfileBloc(
      ordersDataSource: OrderRemoteDataSource(getIt<Dio>()),
      catalogRepository: getIt<CatalogRepository>(),
      cartBloc: getIt<CartBloc>(),
    ),
    dispose: (bloc) => bloc.close(),
  );
}
