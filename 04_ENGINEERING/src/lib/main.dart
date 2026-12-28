import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/di/injection.dart';
import 'core/theme/wolt_colors.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/cart/presentation/bloc/cart_bloc.dart';
import 'features/dark_store/presentation/bloc/dark_store_bloc.dart';
import 'features/dark_store/presentation/bloc/dark_store_event.dart';
import 'features/profile/presentation/bloc/profile_bloc.dart';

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
        BlocProvider<DarkStoreBloc>.value(
          value: getIt<DarkStoreBloc>()..add(const ResolveDarkStoreRequested()),
        ),
        BlocProvider<ProfileBloc>.value(
          value: getIt<ProfileBloc>(),
        )
      ],
      child: MaterialApp(
        title: 'DailyFood',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          scaffoldBackgroundColor: WoltColors.background,
          colorScheme: ColorScheme.fromSeed(
            seedColor: WoltColors.primary,
            primary: WoltColors.primary,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: WoltColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            foregroundColor: WoltColors.textMain,
          ),
          useMaterial3: true,
        ),
        home: const LoginPage(),
      ),
    );
  }
}
