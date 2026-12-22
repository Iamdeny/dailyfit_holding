import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../domain/models/food_item.dart';

class FoodDetailsSheet extends StatefulWidget {
  final FoodItem item;

  const FoodDetailsSheet({super.key, required this.item});

  @override
  State<FoodDetailsSheet> createState() => _FoodDetailsSheetState();
}

class _FoodDetailsSheetState extends State<FoodDetailsSheet> {
  int _selectedQty = 1;
  bool _showLimitWarn = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isOutOfStock = !item.isAvailable || item.availableQuantity <= 0;

    return BlocBuilder<CartBloc, CartState>(
      builder: (context, cartState) {
        int alreadyInCart = 0;
        for (final ci in cartState.items) {
          if (ci.foodItem.id == item.id) {
            alreadyInCart = ci.quantity;
            break;
          }
        }

        final remainingCanAdd =
            (item.availableQuantity - alreadyInCart).clamp(0, 9999);
        final effectiveQty = remainingCanAdd <= 0
            ? 0
            : (_selectedQty > remainingCanAdd ? remainingCanAdd : _selectedQty);
        final totalPrice = (item.price * effectiveQty).toInt();

        return Container(
          decoration: const BoxDecoration(
            color: WoltColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Полноширинное фото сверху с плавающей кнопкой закрытия × (как в Wolt)
                Stack(
                  children: [
                    Container(
                      color: Colors.white,
                      height: 240,
                      width: double.infinity,
                      child: Image.network(
                        item.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, err, stack) => Container(
                          color: WoltColors.primaryLight,
                          child: const Center(
                            child: Icon(
                              Icons.shopping_basket_outlined,
                              size: 64,
                              color: WoltColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      right: 14,
                      child: Material(
                        color: WoltColors.surface,
                        elevation: 3,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.pop(context);
                          },
                          child: const SizedBox(
                            width: 38,
                            height: 38,
                            child: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: WoltColors.textMain,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Название товара
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: WoltColors.textMain,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Цена фирменным голубым + отдел + остаток на складе
                      Row(
                        children: [
                          Text(
                            '${item.price.toInt()} ₽',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: WoltColors.primary,
                            ),
                          ),
                          if (item.category.trim().isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: WoltColors.primaryLight,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.category,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: WoltColors.primary,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isOutOfStock
                                  ? WoltColors.statusOffBg
                                  : WoltColors.statusReadyBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isOutOfStock
                                  ? 'Нет в наличии'
                                  : 'На складе: ${item.availableQuantity} шт.',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isOutOfStock
                                    ? WoltColors.statusOffText
                                    : WoltColors.statusReadyText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          item.description,
                          style: const TextStyle(
                            fontSize: 14,
                            color: WoltColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (_showLimitWarn) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF4E5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            alreadyInCart > 0
                                ? 'В корзине уже $alreadyInCart шт. — на складе всего ${item.availableQuantity} шт.'
                                : 'На складе всего ${item.availableQuantity} шт.',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFB76E00),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      // Фирменная двойная нижняя панель Wolt: степпер слева + кнопка «Добавить за N ₽» справа
                      if (isOutOfStock || remainingCanAdd <= 0)
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: WoltColors.background,
                              foregroundColor: WoltColors.textSecondary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: Text(
                              isOutOfStock
                                  ? 'Товар закончился на складе'
                                  : 'Максимум (${item.availableQuantity} шт.) уже в корзине',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        )
                      else
                        Row(
                          children: [
// Степпер количества - 1 + слева (как в Wolt)
                            Container(
                              height: 54,
                              decoration: BoxDecoration(
                                color: WoltColors.primaryLight,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: effectiveQty <= 1
                                        ? null
                                        : () {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              _selectedQty = effectiveQty - 1;
                                              _showLimitWarn = false;
                                            });
                                          },
                                    icon: Icon(
                                      Icons.remove,
                                      size: 20,
                                      color: effectiveQty <= 1
                                          ? WoltColors.textSecondary
                                          : WoltColors.primary,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text(
                                      '$effectiveQty',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: WoltColors.primary,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      if (effectiveQty >= remainingCanAdd) {
                                        HapticFeedback.lightImpact();
                                        setState(() => _showLimitWarn = true);
                                        return;
                                      }
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        _selectedQty = effectiveQty + 1;
                                        _showLimitWarn = false;
                                      });
                                    },
                                    icon: Icon(
                                      Icons.add,
                                      size: 20,
                                      color: effectiveQty >= remainingCanAdd
                                          ? WoltColors.textSecondary
                                          : WoltColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
// Кнопка «Добавить за 590 ₽» справа
                            Expanded(
                              child: SizedBox(
                                height: 54,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: WoltColors.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () {
                                    HapticFeedback.mediumImpact();
                                    final bloc = context.read<CartBloc>();
                                    for (int i = 0; i < effectiveQty; i++) {
                                      bloc.add(AddFoodToCart(item));
                                    }
                                    Navigator.pop(context);
                                  },
                                  child: Text(
                                    'Добавить за $totalPrice ₽',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
