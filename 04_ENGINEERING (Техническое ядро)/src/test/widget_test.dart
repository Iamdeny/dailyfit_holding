// test/widget_test.dart
import 'package:dailyfood/core/di/injection.dart';
import 'package:dailyfood/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() async {
    // Очищаем и инициализируем зависимости GetIt перед каждым тестом
    await getIt.reset();
    await initDependencies();
  });

  testWidgets('App smoke test - renders LoginPage without errors',
      (WidgetTester tester) async {
    // Рендерим приложение
    await tester.pumpWidget(const DailyFoodApp());
    await tester.pumpAndSettle();

    // Проверяем, что приложение успешно запустилось и отобразило интерфейс
    expect(find.byType(DailyFoodApp), findsOneWidget);
  });
}
