import 'package:get_it/get_it.dart';

import '../../features/auth/data/auth_repository_impl.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/cart/presentation/bloc/cart_bloc.dart';
import '../../features/catalog/data/catalog_repository_impl.dart';
import '../../features/catalog/domain/catalog_repository.dart';
import '../../features/catalog/presentation/bloc/catalog_bloc.dart';
import '../../features/orders/presentation/bloc/order_bloc.dart';

final getIt = GetIt.instance;

Future<void> initDependencies() async {
  // Auth
  getIt.registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl());
  getIt.registerFactory<AuthBloc>(() => AuthBloc(getIt<AuthRepository>()));

  // Catalog
  getIt.registerLazySingleton<CatalogRepository>(() => CatalogRepositoryImpl());
  getIt.registerFactory<CatalogBloc>(
      () => CatalogBloc(getIt<CatalogRepository>()));

  // Внутри initDependencies():
  getIt.registerLazySingleton<CartBloc>(() => CartBloc());

  // Внутри initDependencies():
  getIt.registerFactory<OrderBloc>(() => OrderBloc());
}
