import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/models/cart_item.dart';
import 'cart_event.dart';
import 'cart_state.dart';

class CartBloc extends Bloc<CartEvent, CartState> {
  CartBloc() : super(const CartState()) {
    on<AddFoodToCart>(_onAddToCart);
    on<RemoveFoodFromCart>(_onRemoveFromCart);
    on<UpdateQuantity>(_onUpdateQuantity);
    on<ClearCart>(_onClearCart);
  }

  void _onAddToCart(AddFoodToCart event, Emitter<CartState> emit) {
    final updatedItems = List<CartItem>.from(state.items);
    final index =
        updatedItems.indexWhere((i) => i.foodItem.id == event.foodItem.id);

    if (index >= 0) {
      final existing = updatedItems[index];
      updatedItems[index] = existing.copyWith(quantity: existing.quantity + 1);
    } else {
      updatedItems.add(CartItem(foodItem: event.foodItem));
    }

    emit(CartState(items: updatedItems));
  }

  void _onRemoveFromCart(RemoveFoodFromCart event, Emitter<CartState> emit) {
    final updatedItems =
        state.items.where((i) => i.foodItem.id != event.foodId).toList();
    emit(CartState(items: updatedItems));
  }

  void _onUpdateQuantity(UpdateQuantity event, Emitter<CartState> emit) {
    if (event.quantity <= 0) {
      add(RemoveFoodFromCart(event.foodId));
      return;
    }

    final updatedItems = state.items.map((i) {
      if (i.foodItem.id == event.foodId) {
        return i.copyWith(quantity: event.quantity);
      }
      return i;
    }).toList();

    emit(CartState(items: updatedItems));
  }

  void _onClearCart(ClearCart event, Emitter<CartState> emit) {
    emit(const CartState(items: []));
  }
}
