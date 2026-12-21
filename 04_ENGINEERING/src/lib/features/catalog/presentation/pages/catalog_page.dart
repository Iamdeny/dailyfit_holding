import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../../cart/presentation/pages/cart_page.dart';
import '../../../orders/presentation/pages/order_tracking_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../domain/models/food_item.dart';
import '../bloc/catalog_bloc.dart';
import '../bloc/catalog_event.dart';
import '../bloc/catalog_state.dart';
import '../widgets/catalog_shimmer.dart';
import '../widgets/food_details_sheet.dart';
import '../widgets/smart_header.dart';
import '../widgets/sticky_cart_bar.dart';
import '../widgets/stories_bar.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCat = 'Все';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CatalogBloc>(
      create: (_) => getIt<CatalogBloc>()..add(LoadCatalogRequested()),
      child: Scaffold(
        backgroundColor: WoltColors.background,
        appBar: AppBar(
          backgroundColor: WoltColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: WoltColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'DailyFood',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Мирный',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: WoltColors.textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.delivery_dining_outlined,
                  color: WoltColors.primary),
              tooltip: 'Активный заказ',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OrderTrackingPage(),
                  ),
                );
              },
            ),
            IconButton(
              icon:
                  const Icon(Icons.person_outline, color: WoltColors.textMain),
              tooltip: 'Профиль и заказы',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ProfilePage(),
                  ),
                );
              },
            ),
            BlocBuilder<CartBloc, CartState>(
              builder: (context, state) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.shopping_bag_outlined,
                          color: WoltColors.textMain),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CartPage(),
                          ),
                        );
                      },
                    ),
                    if (state.totalQuantity > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: WoltColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${state.totalQuantity}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: BlocBuilder<CatalogBloc, CatalogState>(
          builder: (context, state) {
            if (state is CatalogLoading) {
              return const CatalogShimmer();
            }

            if (state is CatalogError) {
              return Center(
                child: Text(
                  'Ошибка загрузки меню: ${state.message}',
                  style: const TextStyle(color: WoltColors.statusOffText),
                ),
              );
            }

            if (state is CatalogLoaded) {
              final res = Responsive(context);

              // Динамически собираем категории из реальных товаров витрины
              final categories = <String>{'Все'};
              for (final item in state.items) {
                if (item.category.trim().isNotEmpty) {
                  categories.add(item.category.trim());
                }
              }

              final filteredItems = state.items.where((item) {
                final matchesCat = _selectedCat == 'Все' ||
                    item.category.trim() == _selectedCat;
                final q = _searchQuery.trim().toLowerCase();
                final matchesSearch = q.isEmpty ||
                    item.name.toLowerCase().contains(q) ||
                    item.description.toLowerCase().contains(q);
                return matchesCat && matchesSearch;
              }).toList();

              return RefreshIndicator(
                onRefresh: () async {
                  context.read<CatalogBloc>().add(LoadCatalogRequested());
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(res.padding(16.0)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SmartHeader(),
                      // Поиск по товарам
                      TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'Поиск продуктов и блюд...',
                          prefixIcon: const Icon(Icons.search,
                              color: WoltColors.textSecondary),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: WoltColors.surface,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide:
                                const BorderSide(color: WoltColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide:
                                const BorderSide(color: WoltColors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const StoriesBar(),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: categories
                              .map((cat) => _buildCategoryChip(
                                    cat,
                                    _selectedCat == cat,
                                  ))
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (filteredItems.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: WoltColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: WoltColors.border),
                          ),
                          child: const Center(
                            child: Text(
                              'По вашему запросу ничего не найдено',
                              style: TextStyle(color: WoltColors.textSecondary),
                            ),
                          ),
                        )
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: res.gridCrossAxisCount,
                            childAspectRatio: res.gridAspectRatio,
                            crossAxisSpacing: res.padding(12),
                            mainAxisSpacing: res.padding(12),
                          ),
                          itemCount: filteredItems.length,
                          itemBuilder: (context, index) {
                            return _FoodCard(
                              item: filteredItems[index],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          },
        ),
        bottomNavigationBar: const StickyCartBar(),
      ),
    );
  }

  Widget _buildCategoryChip(String title, bool isSelected) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(title),
        selected: isSelected,
        selectedColor: WoltColors.primary,
        backgroundColor: WoltColors.surface,
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : WoltColors.textMain,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isSelected ? WoltColors.primary : WoltColors.border,
          ),
        ),
        onSelected: (selected) {
          if (!selected) return;
          setState(() => _selectedCat = title);
        },
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  final FoodItem item;
  const _FoodCard({
    required this.item,
  });
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: WoltColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          builder: (_) => FoodDetailsSheet(item: item),
        );
      },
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
              child: Image.network(
                item.imageUrl,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: WoltColors.primaryLight,
                    child: const Center(
                      child: Icon(
                        Icons.shopping_basket_outlined,
                        size: 38,
                        color: WoltColors.primary,
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.description,
                    style: const TextStyle(
                      fontSize: 11,
                      color: WoltColors.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${item.price.toInt()} ₽',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: WoltColors.primary,
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          context.read<CartBloc>().add(AddFoodToCart(item));
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: WoltColors.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.add,
                            color: Colors.white,
                            size: 18,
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
  }
}
