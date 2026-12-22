import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../domain/models/food_item.dart';
import 'food_details_sheet.dart';

/// Двухрядные горизонтальные пилюли «Просмотр по категориям» (1-в-1 как на скриншоте Wolt)
class WoltCategoryPills extends StatelessWidget {
  final List<FoodItem> allItems;
  final String selectedCategory;
  final ValueChanged<String> onSelect;

  const WoltCategoryPills({
    super.key,
    required this.allItems,
    required this.selectedCategory,
    required this.onSelect,
  });

  ({IconData icon, Color color}) _styleForCategory(String cat) {
    final lower = cat.toLowerCase();
    if (lower == 'все') {
      return (icon: Icons.grid_view_rounded, color: WoltColors.primary);
    }
    if (lower.contains('выпеч') ||
        lower.contains('хлеб') ||
        lower.contains('торт')) {
      return (
        icon: Icons.bakery_dining_rounded,
        color: const Color(0xFFD97706)
      );
    }
    if (lower.contains('молоч') ||
        lower.contains('сыр') ||
        lower.contains('яйц')) {
      return (icon: Icons.egg_alt_rounded, color: const Color(0xFF0284C7));
    }
    if (lower.contains('пицц') ||
        lower.contains('готов') ||
        lower.contains('еда')) {
      return (icon: Icons.local_pizza_rounded, color: const Color(0xFFDC2626));
    }
    if (lower.contains('фрукт') ||
        lower.contains('овощ') ||
        lower.contains('ягод')) {
      return (icon: Icons.eco_rounded, color: const Color(0xFF16A34A));
    }
    if (lower.contains('мяс') || lower.contains('рыб')) {
      return (icon: Icons.set_meal_rounded, color: const Color(0xFFE11D48));
    }
    if (lower.contains('напит') ||
        lower.contains('вода') ||
        lower.contains('сок')) {
      return (icon: Icons.local_drink_rounded, color: const Color(0xFF7C3AED));
    }
    return (icon: Icons.shopping_basket_rounded, color: WoltColors.primary);
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String>['Все'];
    for (final item in allItems) {
      final c = item.category.trim();
      if (c.isNotEmpty && !categories.contains(c)) {
        categories.add(c);
      }
    }

    if (categories.length <= 1) return const SizedBox.shrink();

    // Разбиваем категории на 2 горизонтальных ряда, как в Wolt
    final row1 = <String>[];
    final row2 = <String>[];
    for (int i = 0; i < categories.length; i++) {
      if (i % 2 == 0) {
        row1.add(categories[i]);
      } else {
        row2.add(categories[i]);
      }
    }

    Widget buildRow(List<String> items) {
      return SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (ctx, idx) => const SizedBox(width: 8),
          itemBuilder: (context, idx) {
            final cat = items[idx];
            final isSelected = selectedCategory == cat;
            final style = _styleForCategory(cat);

            return InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onSelect(cat);
              },
              borderRadius: BorderRadius.circular(22),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? WoltColors.primary : WoltColors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: isSelected ? WoltColors.primary : WoltColors.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      style.icon,
                      size: 18,
                      color: isSelected ? Colors.white : style.color,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      cat,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : WoltColors.textMain,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Просмотр по категориям',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: WoltColors.textMain,
          ),
        ),
        const SizedBox(height: 12),
        buildRow(row1),
        if (row2.isNotEmpty) ...[
          const SizedBox(height: 8),
          buildRow(row2),
        ],
        const SizedBox(height: 18),
      ],
    );
  }
}

/// Карточка товара Wolt Market (цена фирменным голубым под фото, название и плавающий счётчик)
class WoltProductCard extends StatelessWidget {
  final FoodItem item;

  const WoltProductCard({super.key, required this.item});

  void _openDetails(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WoltColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FoodDetailsSheet(item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOutOfStock = !item.isAvailable || item.availableQuantity <= 0;
    final isLowStock = !isOutOfStock &&
        item.availableQuantity > 0 &&
        item.availableQuantity <= 7;

    return Opacity(
      opacity: isOutOfStock ? 0.6 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: WoltColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WoltColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 11,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: () => _openDetails(context),
                    child: Container(
                      color: Colors.white,
                      child: Image.network(
                        item.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, err, stack) => Container(
                          color: WoltColors.primaryLight,
                          child: const Center(
                            child: Icon(
                              Icons.shopping_basket_outlined,
                              size: 36,
                              color: WoltColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (isOutOfStock)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: _badge(
                        'Разобрали',
                        WoltColors.statusOffBg,
                        WoltColors.statusOffText,
                      ),
                    )
                  else if (isLowStock)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: _badge(
                        'Осталось ${item.availableQuantity} шт.',
                        const Color(0xFFFFF4E5),
                        const Color(0xFFB76E00),
                      ),
                    ),
                  if (!isOutOfStock)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: BlocBuilder<CartBloc, CartState>(
                          builder: (context, cartState) {
                        int qty = 0;
                        for (final ci in cartState.items) {
                          if (ci.foodItem.id == item.id) {
                            qty = ci.quantity;
                            break;
                          }
                        }

                        if (qty == 0) {
                          return Material(
                            color: WoltColors.surface,
                            elevation: 3,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                context
                                    .read<CartBloc>()
                                    .add(AddFoodToCart(item));
                              },
                              child: const SizedBox(
                                width: 36,
                                height: 36,
                                child: Icon(
                                  Icons.add,
                                  color: WoltColors.primary,
                                  size: 22,
                                ),
                              ),
                            ),
                          );
                        }
                        final reachedMax = qty >= item.availableQuantity;
                        return Material(
                          color: WoltColors.primary,
                          elevation: 3,
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            height: 36,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(12),
                                  ),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    context.read<CartBloc>().add(
                                          UpdateQuantity(item.id, qty - 1),
                                        );
                                  },
                                  child: const SizedBox(
                                    width: 32,
                                    height: 36,
                                    child: Icon(
                                      Icons.remove,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Text(
                                    '$qty',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  borderRadius: const BorderRadius.horizontal(
                                    right: Radius.circular(12),
                                  ),
                                  onTap: () {
                                    if (reachedMax) {
                                      HapticFeedback.lightImpact();
                                      ScaffoldMessenger.of(context)
                                          .clearSnackBars();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          duration: const Duration(seconds: 2),
                                          content: Text(
                                            'На складе осталось всего ${item.availableQuantity} шт.',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    HapticFeedback.selectionClick();
                                    context
                                        .read<CartBloc>()
                                        .add(AddFoodToCart(item));
                                  },
                                  child: SizedBox(
                                    width: 32,
                                    height: 36,
                                    child: Icon(
                                      Icons.add,
                                      color: reachedMax
                                          ? Colors.white54
                                          : Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                ],
              ),
            ),
// Нижняя часть как на скриншоте Wolt: голубая цена, затем название в 2 строки
            Expanded(
              flex: 8,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openDetails(context),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.price.toInt()} ₽',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: WoltColors.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          height: 1.2,
                          color: WoltColors.textMain,
                        ),
                      ),
                      if (item.description.isNotEmpty) ...[
                        const Spacer(),
                        Text(
                          item.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: fg,
        ),
      ),
    );
  }
}
