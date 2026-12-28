import 'package:flutter_test/flutter_test.dart';
import 'package:dailyfood/features/cart/data/datasources/cart_local_data_source.dart';
import 'package:dailyfood/features/cart/domain/models/cart_item.dart';
import 'package:dailyfood/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:dailyfood/features/catalog/domain/catalog_repository.dart';
import 'package:dailyfood/features/catalog/domain/models/food_item.dart';
import 'package:dailyfood/features/orders/data/datasources/order_remote_data_source.dart';
import 'package:dailyfood/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:dailyfood/features/profile/presentation/bloc/profile_event.dart';
import 'package:dailyfood/features/profile/presentation/bloc/profile_state.dart';

class _FakeCartStorage extends CartLocalDataSource {
  @override
  Future<List<CartItem>> loadCart() async => [];

  @override
  Future<void> saveCart(List<CartItem> items) async {}

  @override
  Future<void> clearCart() async {}
}

class _FakeOrdersDataSource implements OrderRemoteDataSource {
  final List<Map<String, dynamic>> stubOrders;
  _FakeOrdersDataSource(this.stubOrders);

  @override
  Future<List<Map<String, dynamic>>> listMyOrders({
    int limit = 20,
    int offset = 0,
  }) async =>
      stubOrders;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCatalogRepository implements CatalogRepository {
  final List<FoodItem> items;
  _FakeCatalogRepository(this.items);

  @override
  Future<List<FoodItem>> getFoodItems({String? category}) async => items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('ProfileBloc loads orders and repeats available items into CartBloc',
      () async {
    final milk = FoodItem(
      id: 'prod-milk',
      name: 'Молоко Мирнинское 3.2%',
      description: '1 л',
      price: 125,
      imageUrl: '',
      category: 'Молочка',
      isAvailable: true,
      availableQuantity: 2,
    );

    final ordersStub = [
      {
        'id': 'ord-1',
        'status': 'delivered',
        'total_amount': 375,
        'items': [
          {
            'product_id': 'prod-milk',
            'quantity': 3
          }, // запросили 3, на складе только 2
        ],
      },
    ];

    final cartBloc = CartBloc(localDataSource: _FakeCartStorage());
    final profileBloc = ProfileBloc(
      ordersDataSource: _FakeOrdersDataSource(ordersStub),
      catalogRepository: _FakeCatalogRepository([milk]),
      cartBloc: cartBloc,
    );

    // 1. Проверяем загрузку истории заказов и подсчёт купленных товаров
    profileBloc.add(const LoadProfileOrders());
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(profileBloc.state.isLoadingOrders, false);
    expect(profileBloc.state.orders.length, 1);
    expect(profileBloc.state.uniqueBoughtCount, 1);

    // 2. Проверяем повтор заказа с учётом реального остатка на складе (2 из 3)
    profileBloc.add(RepeatProfileOrder(ordersStub.first));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(profileBloc.state.feedback.type, ProfileFeedbackType.navigateToCart);
    expect(cartBloc.state.items.length, 1);
    expect(cartBloc.state.items.first.quantity, 2);

    await profileBloc.close();
    await cartBloc.close();
  });
}
