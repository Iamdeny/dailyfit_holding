import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../catalog/domain/catalog_repository.dart';
import '../../../catalog/domain/models/food_item.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../../orders/data/datasources/order_remote_data_source.dart';
import '../../../orders/presentation/pages/checkout_page.dart';
import '../bloc/cart_bloc.dart';
import '../bloc/cart_event.dart';
import '../bloc/cart_state.dart';
import '../widgets/wolt_cart_widgets.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  Map<String, StockConflict> _conflictsByProductId = {};
  String? _limitWarnProductId;
  List<FoodItem> _upsellCatalog = [];
  final TextEditingController _pickerNoteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _syncLiveStockAndUpsell();
  }

  @override
  void dispose() {
    _pickerNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _syncLiveStockAndUpsell() async {
    try {
      final fresh = await getIt<CatalogRepository>().getFoodItems();
      if (!mounted) return;
      context.read<CartBloc>().add(SyncCartStock(fresh));
      setState(() => _upsellCatalog = fresh);
    } catch (_) {}
  }

  void _fixAllConflicts(CartBloc cartBloc) {
    for (final c in _conflictsByProductId.values) {
      cartBloc.add(UpdateQuantity(c.productId, c.availableQty));
    }
    setState(() {
      _conflictsByProductId = {};
      _limitWarnProductId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WoltColors.background,
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Ваш заказ',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          BlocBuilder<CartBloc, CartState>(
            builder: (context, state) {
              if (state.items.isEmpty) return const SizedBox.shrink();
              return TextButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _conflictsByProductId = {};
                    _limitWarnProductId = null;
                  });
                  context.read<CartBloc>().add(ClearCart());
                },
                child: const Text(
                  'Очистить',
                  style: TextStyle(
                    color: WoltColors.statusOffText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<CartBloc, CartState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: const BoxDecoration(
                        color: WoltColors.primaryLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                        size: 56,
                        color: WoltColors.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'В корзине пока пусто',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: WoltColors.textMain,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Добавьте свежие продукты из каталога даркстора',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: WoltColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WoltColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Вернуться в меню',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final activeConflicts = state.items
              .map((it) => _conflictsByProductId[it.foodItem.id])
              .whereType<StockConflict>()
              .toList();
          final hasConflicts = activeConflicts.isNotEmpty;

          final inCartIds = state.items.map((e) => e.foodItem.id).toSet();
          final upsellItems = _upsellCatalog
              .where(
                (f) =>
                    !inCartIds.contains(f.id) &&
                    f.isAvailable &&
                    f.availableQuantity > 0,
              )
              .take(6)
              .toList();
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Шапка доставки Wolt (откуда и за сколько минут)
                    BlocBuilder<DarkStoreBloc, DarkStoreState>(
                      builder: (context, dsState) {
                        final storeName = dsState is DarkStoreLoaded
                            ? dsState.darkStore.name
                            : 'DailyFood Dark Store';
                        final isBusy = dsState is DarkStoreLoaded &&
                            dsState.darkStore.isBusyNow;
                        final etaMin = dsState is DarkStoreLoaded
                            ? dsState.darkStore.estimatedDeliveryMin
                            : 15;
                        final extraMin = dsState is DarkStoreLoaded
                            ? dsState.darkStore.busyExtraMinutes
                            : 0;

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: WoltColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isBusy
                                  ? const Color(0xFFB76E00)
                                      .withValues(alpha: 0.35)
                                  : WoltColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isBusy
                                      ? const Color(0xFFFFF4E5)
                                      : WoltColors.primaryLight,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isBusy
                                      ? Icons.local_fire_department_rounded
                                      : Icons.delivery_dining,
                                  color: isBusy
                                      ? const Color(0xFFD92D20)
                                      : WoltColors.primary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      storeName,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isBusy
                                          ? 'Повышенный спрос (+$extraMin мин) • ~$etaMin–${etaMin + 5} мин'
                                          : 'Экспресс-доставка ~$etaMin–${etaMin + 5} мин',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isBusy
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                        color: isBusy
                                            ? const Color(0xFFB76E00)
                                            : WoltColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: isBusy
                                      ? const Color(0xFFFFF4E5)
                                      : WoltColors.statusReadyBg,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '$etaMin мин',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isBusy
                                        ? const Color(0xFFD92D20)
                                        : WoltColors.statusReadyText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 12),
                    const SizedBox(height: 12),
                    BlocBuilder<DarkStoreBloc, DarkStoreState>(
                      builder: (context, dsState) {
                        final threshold = dsState is DarkStoreLoaded
                            ? dsState.darkStore.freeDeliveryThreshold
                            : 1000.0;
                        return WoltFreeDeliveryBar(
                          currentAmount: state.totalAmount,
                          freeThreshold: threshold,
                        );
                      },
                    ),

                    if (hasConflicts) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: WoltColors.statusOffBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color:
                                WoltColors.statusOffText.withValues(alpha: 0.3),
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
                    ],
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Состав заказа',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: WoltColors.primary,
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text(
                            'Добавить ещё',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...state.items.map((item) {
                      final conflict = _conflictsByProductId[item.foodItem.id];
                      final maxStock = item.foodItem.availableQuantity;
                      final isLowStock =
                          conflict != null && conflict.availableQty > 0;
                      final reachedMax = isLowStock ||
                          (maxStock > 0 && item.quantity >= maxStock);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: WoltCartItemTile(
                          item: item,
                          conflict: conflict,
                          showMaxLimitWarn:
                              _limitWarnProductId == item.foodItem.id,
                          onIncrement: () {
                            if (reachedMax) {
                              setState(
                                () => _limitWarnProductId = item.foodItem.id,
                              );
                              return;
                            }
                            context.read<CartBloc>().add(
                                  UpdateQuantity(
                                    item.foodItem.id,
                                    item.quantity + 1,
                                  ),
                                );
                          },
                          onDecrement: () {
                            final nextQty = item.quantity - 1;
                            context.read<CartBloc>().add(
                                  UpdateQuantity(item.foodItem.id, nextQty),
                                );
                            if (_limitWarnProductId == item.foodItem.id) {
                              setState(() => _limitWarnProductId = null);
                            }
                            if (conflict != null &&
                                nextQty <= conflict.availableQty) {
                              setState(() {
                                _conflictsByProductId.remove(item.foodItem.id);
                              });
                            }
                          },
                          onRemoveOutOfStock: () {
                            context
                                .read<CartBloc>()
                                .add(UpdateQuantity(item.foodItem.id, 0));
                            setState(() {
                              _conflictsByProductId.remove(item.foodItem.id);
                            });
                          },
                        ),
                      );
                    }),
                    WoltCartUpsellRow(
                      suggestions: upsellItems,
                      onAdd: (food) {
                        context.read<CartBloc>().add(AddFoodToCart(food));
                      },
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: WoltColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: WoltColors.border),
                      ),
                      child: TextField(
                        controller: _pickerNoteCtrl,
                        decoration: const InputDecoration(
                          icon: Icon(
                            Icons.edit_note,
                            color: WoltColors.textSecondary,
                          ),
                          hintText:
                              'Комментарий для сборщика (пожелания к упаковке)',
                          hintStyle: TextStyle(fontSize: 13),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    WoltReceiptSummary(
                      itemsCount: state.totalQuantity,
                      itemsTotal: state.totalAmount,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: const BoxDecoration(
                  color: WoltColors.surface,
                  border: Border(top: BorderSide(color: WoltColors.border)),
                ),
                child: SafeArea(
                  child: BlocBuilder<DarkStoreBloc, DarkStoreState>(
                    builder: (context, dsState) {
                      final isStoreClosed = dsState is DarkStoreError;
                      return SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isStoreClosed
                                ? WoltColors.textSecondary
                                : (hasConflicts
                                    ? WoltColors.statusOffText
                                    : WoltColors.primary),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: isStoreClosed
                              ? null
                              : () async {
                                  if (hasConflicts) {
                                    _fixAllConflicts(context.read());
                                    return;
                                  }
                                  final result =
                                      await Navigator.push<List<StockConflict>>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (ctx) => CheckoutPage(
                                        initialPickerNote:
                                            _pickerNoteCtrl.text.trim(),
                                      ),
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
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${state.totalQuantity}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  isStoreClosed
                                      ? 'Даркстор закрыт • С 08:00'
                                      : (hasConflicts
                                          ? 'Обновить корзину и продолжить'
                                          : 'Перейти к оформлению'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Text(
                                '${state.totalAmount.toInt()} ₽',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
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
