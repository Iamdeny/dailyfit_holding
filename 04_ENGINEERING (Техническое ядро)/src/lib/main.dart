import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/dark_store/data/dark_store_repository.dart';
import '../../features/dark_store/presentation/bloc/dark_store_bloc.dart';
import '../services/location_service.dart';
import 'core/di/injection.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/cart/presentation/bloc/cart_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initDependencies();

  runApp(const DailyFoodApp());
}

class DailyFoodApp extends StatelessWidget {
  const DailyFoodApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          create: (_) => getIt<AuthBloc>(),
        ),
        BlocProvider<CartBloc>.value(
          value: getIt<CartBloc>(),
        ),
        BlocProvider<DarkStoreBloc>(
          create: (_) => getIt<DarkStoreBloc>()
            ..add(
              const ResolveDarkStoreRequested(),
            ),
        ),
      ],
      child: MaterialApp(
        title: 'DailyFood',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.orangeAccent,
          ),
          useMaterial3: true,
        ),
        home: const LoginPage(),
      ),
    );
  }
}
