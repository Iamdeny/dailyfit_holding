import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:dailyfood/main_admin.dart' as admin_app;

Future<void> waitForFinder(WidgetTester tester, Finder finder,
    {int timeoutSeconds = 10}) async {
  final end = DateTime.now().add(Duration(seconds: timeoutSeconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 300));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('E2E тест админки: вход, просмотр заказов и исключение позиции',
      (WidgetTester tester) async {
    admin_app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // 1. Вводим 10 цифр номера администратора
    final phoneField = find.byType(TextField).first;
    expect(phoneField, findsOneWidget);
    await tester.enterText(phoneField, '9142583760');
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    // 2. Нажимаем кнопку входа
    final loginBtn = find.widgetWithText(ElevatedButton, 'Войти в админку');
    expect(loginBtn, findsOneWidget);
    await tester.tap(loginBtn);

    // 3. Ждем загрузки списка дарксторов и появления меню «Заказы»
    final ordersTabBtn = find.text('Заказы');
    await waitForFinder(tester, ordersTabBtn, timeoutSeconds: 10);
    expect(ordersTabBtn, findsOneWidget);

    await tester.tap(ordersTabBtn);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // 4. Ищем карточку заказа строго по формату DF-XXXXXX
    final orderCard = find.textContaining(RegExp(r'^DF-[A-Z0-9]{6}$')).first;
    await waitForFinder(tester, orderCard, timeoutSeconds: 8);
    expect(orderCard, findsOneWidget,
        reason: 'В списке активных заказов нет ни одного заказа DF-XXXXXX');

    await tester.tap(orderCard);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // 5. Проверяем открытие шторки с чеком
    expect(find.text('Состав заказа (чек)'), findsOneWidget);

    // 6. Исключаем позицию только если в заказе минимум 2 активных товара
    final removeIcons = find.byIcon(Icons.remove_circle_outline);
    if (removeIcons.evaluate().length >= 2) {
      await tester.tap(removeIcons.first);
      await tester.pumpAndSettle(const Duration(seconds: 1));

      final dialogConfirmBtn = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(ElevatedButton),
      );
      expect(dialogConfirmBtn, findsOneWidget);
      await tester.tap(dialogConfirmBtn);

      final excludedLabel = find.textContaining('Исключён');
      await waitForFinder(tester, excludedLabel, timeoutSeconds: 8);
      expect(excludedLabel, findsAtLeastNWidgets(1));
    }
  });
}
