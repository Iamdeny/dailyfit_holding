# Product Analytics & Event Taxonomy

> **Проект:** «Северный Самокат» (г. Мирный, Якутия)  
> **Инструменты:** AppMetrika + Amplitude / Sentry  
> **Правило наименования:** `snake_case` (объект_действие)

---

## 1. Ключевые события воронки (Core Funnel Events)

| Название события (Event) | Где срабатывает (Trigger) | Параметры (Properties) | Зачем измеряем |
| :--- | :--- | :--- | :--- |
| `app_opened` | Запуск мобильного приложения | `is_first_launch` (bool), `platform` (iOS/Android), `temp_celsius` (int) | DAU/MAU, удержание и запуск в мороз |
| `address_selected` | Выбор/подтверждение адреса в Мирном | `street_name`, `is_in_delivery_zone` (bool) | Конверсия гео-валидации |
| `category_viewed` | Переход в категорию каталога | `category_id`, `category_name` | Популярность категорий |
| `product_added_to_cart` | Добавление товара в корзину | `product_id`, `product_name`, `price`, `stock_quantity` | Формирование спроса и средний чек |
| `cart_viewed` | Переход на экран корзины | `cart_total_amount`, `items_count` | Готовность к оформлению |
| `checkout_started` | Нажатие «Оформить заказ» | `cart_total_amount`, `is_logged_in` (bool) | Старт оформления (вход в checkout) |
| `order_paid` | Успешная оплата через СБП / СберПэй | `order_id`, `total_amount`, `payment_method`, `items_count` | **Основная метрика (Revenue & Order Count)** |

---

## 2. Операционные события и WMS/Курьеры (Ops & Delivery Events)

| Название события (Event) | Где срабатывает (Trigger) | Параметры (Properties) | Зачем измеряем |
| :--- | :--- | :--- | :--- |
| `order_assembly_started` | Сборщик принял заказ в работу | `order_id`, `picker_id` | Скорость реакции склада |
| `order_assembled` | Заказ полностью собран и упакован | `order_id`, `assembly_duration_sec`, `has_replacements` (bool) | Эффективность WMS сборки |
| `order_picked_up_by_courier` | Курьер забрал спец-термобокс | `order_id`, `courier_id`, `transport_type` (auto/foot) | Время передачи в доставку |
| `order_delivered` | Заказ передан клиенту у двери | `order_id`, `total_delivery_time_min` | **North Star Metric ("Perfect Order" <20 мин)** |
| `order_cancelled` | Отмена заказа клиентом или системой | `order_id`, `cancel_reason`, `stage` (cart/assembly/transit) | Потери и узкие места |

---

## 3. События удержания и маркетинга (Retention Loops)

| Название события (Event) | Где срабатывает (Trigger) | Параметры (Properties) | Зачем измеряем |
| :--- | :--- | :--- | :--- |
| `push_notification_opened` | Клик по Push-уведомлению | `campaign_id`, `notification_type` (promo/order_status) | Эффективность Push-кампаний |
| `repeat_order_clicked` | Нажатие «Повторить заказ» в профиле | `previous_order_id`, `days_since_last_order` | Скорость и легкий повтор заказов |

---

## 4. Код реализации утилиты аналитики (Flutter / Dart)

Для соблюдения Clean Architecture события отправляются через единый сервис-интерфейс:

```dart
abstract class IAnalyticsService {
  Future<void> logEvent(String name, {Map<String, dynamic>? parameters});
  Future<void> setUserProperty(String name, String value);
  Future<void> setUserId(String userId);
}

class AppAnalyticsService implements IAnalyticsService {
  final AppMetrikaAnalytics _appMetrika;

  AppAnalyticsService(this._appMetrika);

  @override
  Future<void> logEvent(String name, {Map<String, dynamic>? parameters}) async {
    await _appMetrika.reportEvent(name, attributes: parameters);
  }

  @override
  Future<void> setUserProperty(String name, String value) async {
    await _appMetrika.setUserProfileAttribute(name, value);
  }

  @override
  Future<void> setUserId(String userId) async {
    await _appMetrika.setUserProfileId(userId);
  }
}