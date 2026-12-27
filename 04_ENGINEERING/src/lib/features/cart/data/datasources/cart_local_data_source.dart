import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../catalog/domain/models/food_item.dart';
import '../../domain/models/cart_item.dart';

class CartLocalDataSource {
  static const String _storageKey = 'dailyfood_saved_cart_v1';

  Future<List<CartItem>> loadCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return [];

      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) {
        final map = e as Map<String, dynamic>;
        final productMap = map['food_item'] as Map<String, dynamic>;
        final food = FoodItem.fromJson(productMap);
        final qty = (map['quantity'] as num?)?.toInt() ?? 1;
        return CartItem(foodItem: food, quantity: qty);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCart(List<CartItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (items.isEmpty) {
        await prefs.remove(_storageKey);
        return;
      }

      final serialized = items.map((item) {
        return {
          'quantity': item.quantity,
          'food_item': {
            'id': item.foodItem.id,
            'name': item.foodItem.name,
            'description': item.foodItem.description,
            'price': item.foodItem.price,
            'image_url': item.foodItem.imageUrl,
            'category': item.foodItem.category,
            'is_available': item.foodItem.isAvailable,
            'available_quantity': item.foodItem.availableQuantity,
          },
        };
      }).toList();

      await prefs.setString(_storageKey, jsonEncode(serialized));
    } catch (_) {}
  }

  Future<void> clearCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }
}
