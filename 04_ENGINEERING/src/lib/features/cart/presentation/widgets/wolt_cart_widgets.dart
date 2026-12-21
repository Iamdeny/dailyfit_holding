import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../catalog/domain/models/food_item.dart';
import '../../../orders/data/datasources/order_remote_data_source.dart';
import '../../domain/models/cart_item.dart';

class WoltCartItemTile extends StatelessWidget {
  final CartItem item;
  final StockConflict? conflict;
  final bool showMaxLimitWarn;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onRemoveOutOfStock;

  const WoltCartItemTile({
    super.key,
    required this.item,
    required this.conflict,
    required this.showMaxLimitWarn,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemoveOutOfStock,
  });

  @override
  Widget build(BuildContext context) {
    final isOutOfStock = conflict != null && conflict!.availableQty <= 0;
    final isLowStock = conflict != null && conflict!.availableQty > 0;
    final maxStock = item.foodItem.availableQuantity;
    final reachedMax =
        isLowStock || (maxStock > 0 && item.quantity >= maxStock);
    final lineTotal = (item.foodItem.price * item.quantity).toInt();

    return Opacity(
      opacity: isOutOfStock ? 0.65 : 1.0,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: WoltColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                conflict != null ? WoltColors.statusOffText : WoltColors.border,
            width: conflict != null ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Фирменный бейдж количества Wolt слева
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: WoltColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${item.quantity}×',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: WoltColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Название, цена и встроенные статусы склада
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.foodItem.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: WoltColors.textMain,
                          decoration:
                              isOutOfStock ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$lineTotal ₽  •  ${item.foodItem.price.toInt()} ₽/шт.',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: WoltColors.primary,
                        ),
                      ),
                      if (isOutOfStock) ...[
                        const SizedBox(height: 6),
                        _statusPill(
                          'Закончился на складе',
                          WoltColors.statusOffBg,
                          WoltColors.statusOffText,
                        ),
                      ] else if (isLowStock) ...[
                        const SizedBox(height: 6),
                        _statusPill(
                          'Осталось только ${conflict!.availableQty} шт.',
                          const Color(0xFFFFF4E5),
                          const Color(0xFFB76E00),
                        ),
                      ] else if (showMaxLimitWarn) ...[
                        const SizedBox(height: 6),
                        _statusPill(
                          'Максимум $maxStock шт. на складе',
                          const Color(0xFFFFF4E5),
                          const Color(0xFFB76E00),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // Миниатюра фото товара справа (как в Wolt)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    item.foodItem.imageUrl,
                    width: 62,
                    height: 62,
                    fit: BoxFit.cover,
                    errorBuilder: (ctx, err, stack) => Container(
                      width: 62,
                      height: 62,
                      color: WoltColors.primaryLight,
                      child: const Icon(
                        Icons.shopping_basket_outlined,
                        color: WoltColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Нижняя строка управления количеством
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (isOutOfStock)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: WoltColors.statusOffText,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: onRemoveOutOfStock,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Убрать позицию'),
                  )
                else
                  Container(
                    height: 36,
                    decoration: BoxDecoration(
                      color: WoltColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: Icon(
                            item.quantity == 1
                                ? Icons.delete_outline
                                : Icons.remove,
                            size: 18,
                            color: item.quantity == 1
                                ? WoltColors.statusOffText
                                : WoltColors.textMain,
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            onDecrement();
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            '${item.quantity}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: Icon(
                            Icons.add,
                            size: 18,
                            color: reachedMax
                                ? WoltColors.textSecondary
                                : WoltColors.primary,
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            onIncrement();
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusPill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class WoltCartUpsellRow extends StatelessWidget {
  final List<FoodItem> suggestions;
  final ValueChanged<FoodItem> onAdd;

  const WoltCartUpsellRow({
    super.key,
    required this.suggestions,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 8, 4, 10),
          child: Text(
            'Добавить к заказу?',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: WoltColors.textMain,
            ),
          ),
        ),
        SizedBox(
          height: 154,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: suggestions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = suggestions[index];
              return Container(
                width: 126,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: WoltColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: WoltColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              item.imageUrl,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (ctx, err, stack) => Container(
                                color: WoltColors.primaryLight,
                                child: const Center(
                                  child: Icon(
                                    Icons.fastfood_outlined,
                                    color: WoltColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 4,
                            bottom: 4,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                onAdd(item);
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.12),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.add,
                                  size: 18,
                                  color: WoltColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.price.toInt()} ₽',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: WoltColors.primary,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class WoltReceiptSummary extends StatelessWidget {
  final int itemsCount;
  final double itemsTotal;
  const WoltReceiptSummary({
    super.key,
    required this.itemsCount,
    required this.itemsTotal,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: WoltColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WoltColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Детализация стоимости',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _row('Товары ($itemsCount шт.)', '${itemsTotal.toInt()} ₽'),
          const SizedBox(height: 8),
          _row(
            'Доставка курьером',
            'Бесплатно',
            valueColor: WoltColors.statusReadyText,
          ),
          const SizedBox(height: 8),
          _row('Сервисный сбор', '0 ₽'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: WoltColors.border),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Итого',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                '${itemsTotal.toInt()} ₽',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: WoltColors.textMain,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: WoltColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: valueColor ?? WoltColors.textMain,
          ),
        ),
      ],
    );
  }
}

// Сумма порога бесплатной доставки

//---------------------------------------------------
class WoltFreeDeliveryBar extends StatelessWidget {
  final double currentAmount;
  final double freeThreshold;

  const WoltFreeDeliveryBar({
    super.key,
    required this.currentAmount,
    this.freeThreshold = 1000.0,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = (freeThreshold - currentAmount).clamp(0.0, freeThreshold);
    final progress = (currentAmount / freeThreshold).clamp(0.0, 1.0);
    final isUnlocked = remaining <= 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isUnlocked ? WoltColors.statusReadyBg : WoltColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUnlocked
              ? WoltColors.statusReadyText.withValues(alpha: 0.35)
              : WoltColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isUnlocked
                    ? Icons.check_circle_outline
                    : Icons.local_shipping_outlined,
                size: 18,
                color: isUnlocked
                    ? WoltColors.statusReadyText
                    : WoltColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isUnlocked
                      ? 'Бесплатная доставка разблокирована!'
                      : 'Добавьте ещё на ${remaining.toInt()} ₽ до бесплатной доставки',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isUnlocked
                        ? WoltColors.statusReadyText
                        : WoltColors.textMain,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: WoltColors.background,
              valueColor: AlwaysStoppedAnimation<Color>(
                isUnlocked ? WoltColors.statusReadyText : WoltColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
//---------------------------------------------------
