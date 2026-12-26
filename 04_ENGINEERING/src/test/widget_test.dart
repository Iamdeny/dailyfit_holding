import 'package:dailyfood/core/di/injection.dart';
import 'package:dailyfood/features/auth/presentation/pages/login_page.dart';
import 'package:dailyfood/features/dark_store/presentation/bloc/dark_store_bloc.dart';
import 'package:dailyfood/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    await initDependencies();
  });

  tearDownAll(() async {
    await getIt.reset();
  });

  testWidgets('App smoke test - renders LoginPage without errors',
      (tester) async {
    await tester.pumpWidget(const DailyFoodApp());
    // pumpAndSettle может зависнуть, если SSE успеет запустить новый цикл;
    // фиксированный pump надёжнее для smoke-теста
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(LoginPage), findsOneWidget);

    // КРИТИЧНО: отменить pending-таймер SSE до выхода из testWidgets.
    // _verifyInvariants проверяет !timersPending ДО tearDown,
    // поэтому close() должен быть здесь, в теле теста.
    await getIt<DarkStoreBloc>().close();
    await tester.pump();
  });
}
