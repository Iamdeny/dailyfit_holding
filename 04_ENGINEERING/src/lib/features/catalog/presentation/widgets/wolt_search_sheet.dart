import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../../cart/presentation/pages/cart_page.dart';
import '../../domain/models/food_item.dart';
import '../bloc/catalog_bloc.dart';
import '../bloc/catalog_state.dart';
import 'wolt_market_widgets.dart';

class WoltSearchOverlay extends StatefulWidget {
  final VoidCallback onClose;

  const WoltSearchOverlay({super.key, required this.onClose});

  @override
  State<WoltSearchOverlay> createState() => _WoltSearchOverlayState();
}

class _WoltSearchOverlayState extends State<WoltSearchOverlay> {
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final res = Responsive(context);
    final pad = res.padding(16.0);

    return Scaffold(
      backgroundColor: WoltColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Верхняя раскрытая строка поиска в стиле Wolt
            Container(
              color: WoltColors.surface,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 46,
                      decoration: BoxDecoration(
                        color: WoltColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border:
                            Border.all(color: WoltColors.primary, width: 1.5),
                      ),
                      child: TextField(
                        controller: _ctrl,
                        focusNode: _focusNode,
                        onChanged: (v) => setState(() => _query = v),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Найти продукты, выпечку, напитки...',
                          hintStyle: const TextStyle(
                            fontSize: 14,
                            color: WoltColors.textSecondary,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: WoltColors.primary,
                            size: 20,
                          ),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    _ctrl.clear();
                                    setState(() => _query = '');
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 11),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      widget.onClose();
                    },
                    child: const Text(
                      'Отмена',
                      style: TextStyle(
                        color: WoltColors.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: WoltColors.border),
            // Тело результатов поиска
            Expanded(
              child: BlocBuilder<CatalogBloc, CatalogState>(
                builder: (context, state) {
                  if (state is! CatalogLoaded) {
                    return const Center(
                      child: Text(
                        'Каталог временно недоступен для поиска',
                        style: TextStyle(color: WoltColors.textSecondary),
                      ),
                    );
                  }

                  final allItems = state.items;
                  final categories = <String>{};
                  for (final item in allItems) {
                    if (item.category.trim().isNotEmpty) {
                      categories.add(item.category.trim());
                    }
                  }

                  final q = _query.trim().toLowerCase();
                  final List<FoodItem> results = q.isEmpty
                      ? const []
                      : allItems.where((item) {
                          return item.name.toLowerCase().contains(q) ||
                              item.description.toLowerCase().contains(q) ||
                              item.category.toLowerCase().contains(q);
                        }).toList();

                  if (q.isEmpty) {
                    return ListView(
                      padding: EdgeInsets.all(pad),
                      children: [
                        const Text(
                          'Быстрый переход по отделам',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.textMain,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: categories.map((cat) {
                            return ActionChip(
                              backgroundColor: WoltColors.surface,
                              side: const BorderSide(color: WoltColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              avatar: const Icon(
                                Icons.search,
                                size: 16,
                                color: WoltColors.primary,
                              ),
                              label: Text(
                                cat,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: WoltColors.textMain,
                                ),
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                _ctrl.text = cat;
                                setState(() => _query = cat);
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    );
                  }

                  if (results.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.search_off_rounded,
                              size: 52,
                              color: WoltColors.textSecondary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'По запросу «$_query» ничего не найдено',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Попробуйте изменить запрос или выберите отдел из списка',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: WoltColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return GridView.builder(
                    padding: EdgeInsets.all(pad),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: res.gridCrossAxisCount,
                      childAspectRatio: 0.72,
                      crossAxisSpacing: res.padding(12),
                      mainAxisSpacing: res.padding(12),
                    ),
                    itemCount: results.length,
                    itemBuilder: (context, index) =>
                        WoltProductCard(item: results[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BlocBuilder<CartBloc, CartState>(
        builder: (context, cartState) {
          if (cartState.totalQuantity <= 0) return const SizedBox.shrink();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: WoltColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CartPage()),
                    );
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'В корзине: ${cartState.totalQuantity} шт.',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${cartState.totalAmount.toInt()} ₽',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
