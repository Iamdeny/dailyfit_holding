import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/datasources/cart_local_data_source.dart';
import '../../domain/models/cart_item.dart';
import 'cart_event.dart';
import 'cart_state.dart';

class CartBloc extends Bloc<CartEvent, CartState> {
  final CartLocalDataSource _localDataSource;

  CartBloc({CartLocalDataSource? localDataSource})
      : _localDataSource = localDataSource ?? CartLocalDataSource(),
        super(const CartState()) {
    on<LoadSavedCart>(_onLoadSavedCart);
    on<AddFoodToCart>(_onAddToCart);
    on<RemoveFoodFromCart>(_onRemoveFromCart);
    on<UpdateQuantity>(_onUpdateQuantity);
    on<ClearCart>(_onClearCart);
    on<SyncCartStock>(_onSyncCartStock);

    add(LoadSavedCart());
  }

  Future<void> _onLoadSavedCart(
    LoadSavedCart event,
    Emitter<CartState> emit,
  ) async {
    final savedItems = await _localDataSource.loadCart();
    if (state.items.isEmpty && savedItems.isNotEmpty) {
      emit(CartState(items: savedItems));
    }
  }

  void _onAddToCart(AddFoodToCart event, Emitter<CartState> emit) {
    final maxStock = event.foodItem.availableQuantity;
    if (!event.foodItem.isAvailable || maxStock <= 0) return;

    final updatedItems = List<CartItem>.from(state.items);
    final index =
        updatedItems.indexWhere((i) => i.foodItem.id == event.foodItem.id);

    if (index >= 0) {
      final existing = updatedItems[index];
      if (existing.quantity >= maxStock) return;
      updatedItems[index] = existing.copyWith(
        quantity: existing.quantity + 1,
      );
    } else {
      updatedItems.add(CartItem(foodItem: event.foodItem));
    }

    emit(CartState(items: updatedItems));
    unawaited(_localDataSource.saveCart(updatedItems));
  }

  void _onRemoveFromCart(RemoveFoodFromCart event, Emitter<CartState> emit) {
    final updatedItems =
        state.items.where((i) => i.foodItem.id != event.foodId).toList();
    emit(CartState(items: updatedItems));
    unawaited(_localDataSource.saveCart(updatedItems));
  }

  void _onUpdateQuantity(UpdateQuantity event, Emitter<CartState> emit) {
    if (event.quantity <= 0) {
      add(RemoveFoodFromCart(event.foodId));
      return;
    }

    final updatedItems = state.items.map((i) {
      if (i.foodItem.id == event.foodId) {
        final maxStock = i.foodItem.availableQuantity;
        final clampedQty = maxStock > 0 && event.quantity > maxStock
            ? maxStock
            : event.quantity;
        return i.copyWith(quantity: clampedQty);
      }
      return i;
    }).toList();

    emit(CartState(items: updatedItems));
    unawaited(_localDataSource.saveCart(updatedItems));
  }

  void _onSyncCartStock(SyncCartStock event, Emitter<CartState> emit) {
    if (state.items.isEmpty) return;

    final freshMap = {for (final f in event.freshCatalog) f.id: f};
    final updatedItems = <CartItem>[];

    for (final ci in state.items) {
      final fresh = freshMap[ci.foodItem.id];
      if (fresh == null) {
        updatedItems.add(ci);
        continue;
      }
      if (!fresh.isAvailable || fresh.availableQuantity <= 0) {
        continue;
      }
      final clampedQty = ci.quantity > fresh.availableQuantity
          ? fresh.availableQuantity
          : ci.quantity;
      updatedItems.add(CartItem(foodItem: fresh, quantity: clampedQty));
    }

    emit(CartState(items: updatedItems));
    unawaited(_localDataSource.saveCart(updatedItems));
  }

  void _onClearCart(ClearCart event, Emitter<CartState> emit) {
    emit(const CartState(items: []));
    unawaited(_localDataSource.clearCart());
  }
}
