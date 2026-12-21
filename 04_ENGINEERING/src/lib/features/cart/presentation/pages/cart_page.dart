import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../orders/data/datasources/order_remote_data_source.dart';
import '../../../orders/presentation/pages/checkout_page.dart';
import '../bloc/cart_bloc.dart';
import '../bloc/cart_event.dart';
import '../bloc/cart_state.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  Map<String, StockConflict> _conflictsByProductId = {};
  String? _limitWarnProductId;

  void _fixAllConflicts(CartBloc cartBloc) {
    for (final c in _conflictsByProductId.values) {
      cartBloc.add(UpdateQuantity(c.productId, c.availableQty));
    }
    setState(() {
      _conflictsByProductId = {};
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WoltColors.background,
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Корзина',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          BlocBuilder<CartBloc, CartState>(
            builder: (context, state) {
              if (state.items.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  color: WoltColors.textSecondary,
                ),
                tooltip: 'Очистить корзину',
                onPressed: () {
                  setState(() => _conflictsByProductId = {});
                  context.read<CartBloc>().add(ClearCart());
                },
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<CartBloc, CartState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shopping_bag_outlined,
                    size: 72,
                    color: WoltColors.textSecondary,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Ваша корзина пуста',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: WoltColors.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          }

          final activeConflicts = state.items
              .map((it) => _conflictsByProductId[it.foodItem.id])
              .whereType<StockConflict>()
              .toList();
          final hasConflicts = activeConflicts.isNotEmpty;

          return Column(
            children: [
              if (hasConflicts)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: WoltColors.statusOffBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: WoltColors.statusOffText.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: WoltColors.statusOffText,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Некоторые товары закончились или их стало меньше на складе',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: WoltColors.statusOffText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: state.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = state.items[index];
                    final conflict = _conflictsByProductId[item.foodItem.id];
                    final isOutOfStock =
                        conflict != null && conflict.availableQty <= 0;
                    final isLowStock =
                        conflict != null && conflict.availableQty > 0;
                    final maxStock = item.foodItem.availableQuantity;
                    final reachedMax = isLowStock ||
                        (maxStock > 0 && item.quantity >= maxStock);

                    return Opacity(
                      opacity: isOutOfStock ? 0.65 : 1.0,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: WoltColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: conflict != null
                                ? WoltColors.statusOffText
                                : WoltColors.border,
                            width: conflict != null ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                item.foodItem.imageUrl,
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                                errorBuilder: (ctx, err, stack) => Container(
                                  width: 60,
                                  height: 60,
                                  color: WoltColors.primaryLight,
                                  child: const Icon(
                                    Icons.shopping_basket,
                                    color: WoltColors.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.foodItem.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      decoration: isOutOfStock
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (isOutOfStock)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: WoltColors.statusOffBg,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'Закончился на складе',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: WoltColors.statusOffText,
                                        ),
                                      ),
                                    )
                                  else if (_limitWarnProductId ==
                                      item.foodItem.id)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFF4E5),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${item.foodItem.price.toInt()} ₽ • Максимум $maxStock шт. на складе',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFFB76E00),
                                        ),
                                      ),
                                    )
                                ],
                              ),
                            ),
                            if (isOutOfStock)
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: WoltColors.statusOffText,
                                ),
                                tooltip: 'Убрать из корзины',
                                onPressed: () {
                                  context
                                      .read<CartBloc>()
                                      .add(UpdateQuantity(item.foodItem.id, 0));
                                  setState(() {
                                    _conflictsByProductId
                                        .remove(item.foodItem.id);
                                  });
                                },
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  color: WoltColors.background,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove, size: 18),
                                      onPressed: () {
                                        final nextQty = item.quantity - 1;
                                        context.read<CartBloc>().add(
                                              UpdateQuantity(
                                                item.foodItem.id,
                                                nextQty,
                                              ),
                                            );
                                        if (_limitWarnProductId ==
                                            item.foodItem.id) {
                                          setState(
                                              () => _limitWarnProductId = null);
                                        }
                                        if (conflict != null &&
                                            nextQty <= conflict.availableQty) {
                                          setState(() {
                                            _conflictsByProductId
                                                .remove(item.foodItem.id);
                                          });
                                        }
                                      },
                                    ),
                                    Text(
                                      '${item.quantity}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        Icons.add,
                                        size: 18,
                                        color: reachedMax
                                            ? WoltColors.textSecondary
                                            : WoltColors.primary,
                                      ),
                                      onPressed: () {
                                        if (reachedMax) {
                                          setState(() => _limitWarnProductId =
                                              item.foodItem.id);
                                          return;
                                        }

                                        context.read<CartBloc>().add(
                                              UpdateQuantity(
                                                item.foodItem.id,
                                                item.quantity + 1,
                                              ),
                                            );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: WoltColors.surface,
                  border: Border(top: BorderSide(color: WoltColors.border)),
                ),
                child: SafeArea(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Итого к оплате',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${state.totalAmount.toInt()} ₽',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: WoltColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hasConflicts
                                ? WoltColors.statusOffText
                                : WoltColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            if (hasConflicts) {
                              _fixAllConflicts(context.read<CartBloc>());
                              return;
                            }
                            final result =
                                await Navigator.push<List<StockConflict>>(
                              context,
                              MaterialPageRoute(
                                builder: (ctx) => const CheckoutPage(),
                              ),
                            );
                            if (result != null &&
                                result.isNotEmpty &&
                                mounted) {
                              setState(() {
                                _conflictsByProductId = {
                                  for (final c in result) c.productId: c,
                                };
                              });
                            }
                          },
                          child: Text(
                            hasConflicts
                                ? 'Обновить корзину и продолжить'
                                : 'Перейти к оформлению',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
