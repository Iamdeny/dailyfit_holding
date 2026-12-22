import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';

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
import '../widgets/active_order_banner.dart';
import '../widgets/catalog_shimmer.dart';
import '../widgets/food_details_sheet.dart';
import '../widgets/smart_header.dart';
import '../widgets/sticky_cart_bar.dart';
import '../widgets/stories_bar.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCat = 'Все';
  Timer? _liveStockTimer;
  CatalogBloc? _catalogBloc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _liveStockTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) {
        _catalogBloc?.add(SilentRefreshCatalogRequested());
        context.read<DarkStoreBloc>().add(const ResolveDarkStoreRequested());
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _catalogBloc?.add(SilentRefreshCatalogRequested());
      context.read<DarkStoreBloc>().add(const ResolveDarkStoreRequested());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _liveStockTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CatalogBloc>(
        create: (_) {
          final bloc = getIt<CatalogBloc>()..add(LoadCatalogRequested());
          _catalogBloc = bloc;
          return bloc;
        },
        child: MultiBlocListener(
          listeners: [
            BlocListener<DarkStoreBloc, DarkStoreState>(
              listener: (context, dsState) {
                if (dsState is DarkStoreLoaded) {
                  context
                      .read<CatalogBloc>()
                      .add(SilentRefreshCatalogRequested());
                }
              },
            ),
            BlocListener<CatalogBloc, CatalogState>(
              listener: (context, catState) {
                if (catState is CatalogLoaded) {
                  context.read<CartBloc>().add(SyncCartStock(catState.items));
                }
              },
            ),
          ],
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
                  icon: const Icon(Icons.person_outline,
                      color: WoltColors.textMain),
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
                  final raw = state.message;
                  String title = 'Даркстор временно недоступен';
                  String subtitle =
                      'Сейчас мы не можем принять заказ по этому адресу. Попробуйте обновить страницу позже.';
                  IconData icon = Icons.nightlight_round;

                  if (raw.contains('паузе')) {
                    title = 'Приём заказов временно на паузе';
                    subtitle =
                        'Склад временно приостановил приём заказов из-за высокой нагрузки. Попробуйте через несколько минут.';
                    icon = Icons.pause_circle_outline;
                  } else if (raw.contains('адресу недоступна')) {
                    title = 'Адрес вне зоны доставки';
                    subtitle =
                        'К сожалению, этот адрес пока за пределами радиуса доставки наших дарксторов.';
                    icon = Icons.location_off_outlined;
                  } else if (raw.contains('закрыт')) {
                    title = 'Даркстор сейчас закрыт';
                    subtitle =
                        'Мы отдыхаем и вернёмся к работе по расписанию. Вы можете проверить режим работы в шапке выше или обновить позже.';
                    icon = Icons.schedule;
                  }

                  return RefreshIndicator(
                    onRefresh: () async {
                      context.read<CatalogBloc>().add(LoadCatalogRequested());
                      context
                          .read<DarkStoreBloc>()
                          .add(const ResolveDarkStoreRequested());
                    },
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        const SmartHeader(),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: WoltColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: WoltColors.border),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: const BoxDecoration(
                                  color: WoltColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(icon,
                                    size: 42, color: WoltColors.primary),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textMain,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                subtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: WoltColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: WoltColors.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () {
                                    context
                                        .read<CatalogBloc>()
                                        .add(LoadCatalogRequested());
                                    context
                                        .read<DarkStoreBloc>()
                                        .add(const ResolveDarkStoreRequested());
                                  },
                                  icon: const Icon(Icons.refresh, size: 20),
                                  label: const Text(
                                    'Проверить снова',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (state is CatalogLoaded) {
                  final res = Responsive(context);
                  final pad = res.padding(16.0);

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
                      context
                          .read<DarkStoreBloc>()
                          .add(const ResolveDarkStoreRequested());
                    },
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(pad, pad, pad, 0),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SmartHeader(),
                                const ActiveOrderBanner(),
                                TextField(
                                  controller: _searchController,
                                  onChanged: (v) =>
                                      setState(() => _searchQuery = v),
                                  decoration: InputDecoration(
                                    hintText: 'Поиск продуктов и блюд...',
                                    prefixIcon: const Icon(Icons.search,
                                        color: WoltColors.textSecondary),
                                    suffixIcon: _searchQuery.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.close,
                                                size: 18),
                                            onPressed: () {
                                              _searchController.clear();
                                              setState(() => _searchQuery = '');
                                            },
                                          )
                                        : null,
                                    filled: true,
                                    fillColor: WoltColors.surface,
                                    contentPadding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: const BorderSide(
                                          color: WoltColors.border),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: const BorderSide(
                                          color: WoltColors.border),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const StoriesBar(),
                              ],
                            ),
                          ),
                        ),
                        // Прилипающая при скролле панель категорий в стиле Wolt
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _StickyCategoriesDelegate(
                            categories: categories.toList(),
                            selectedCategory: _selectedCat,
                            horizontalPadding: pad,
                            onSelect: (cat) =>
                                setState(() => _selectedCat = cat),
                          ),
                        ),
                        if (filteredItems.isEmpty)
                          SliverPadding(
                            padding: EdgeInsets.all(pad),
                            sliver: SliverToBoxAdapter(
                              child: Container(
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
                                    style: TextStyle(
                                        color: WoltColors.textSecondary),
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(pad, 8, pad, 24),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: res.gridCrossAxisCount,
                                childAspectRatio: res.gridAspectRatio,
                                crossAxisSpacing: res.padding(12),
                                mainAxisSpacing: res.padding(12),
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) => _FoodCard(
                                  item: filteredItems[index],
                                ),
                                childCount: filteredItems.length,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
            bottomNavigationBar: BlocBuilder<CatalogBloc, CatalogState>(
              builder: (context, catState) {
                if (catState is CatalogError) return const SizedBox.shrink();
                return const StickyCartBar();
              },
            ),
          ),
        ));
  }
}

class _StickyCategoriesDelegate extends SliverPersistentHeaderDelegate {
  final List categories;
  final String selectedCategory;
  final double horizontalPadding;
  final ValueChanged onSelect;
  const _StickyCategoriesDelegate({
    required this.categories,
    required this.selectedCategory,
    required this.horizontalPadding,
    required this.onSelect,
  });
  @override
  double get minExtent => 56;
  @override
  double get maxExtent => 56;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: WoltColors.background,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 8,
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: categories.map((title) {
          final isSelected = selectedCategory == title;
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
                HapticFeedback.selectionClick();
                onSelect(title);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyCategoriesDelegate oldDelegate) {
    return oldDelegate.selectedCategory != selectedCategory ||
        oldDelegate.categories.length != categories.length;
  }
}

class _FoodCard extends StatelessWidget {
  final FoodItem item;
  const _FoodCard({
    required this.item,
  });
  @override
  Widget build(BuildContext context) {
    final isOutOfStock = !item.isAvailable || item.availableQuantity <= 0;
    final isLowStock = !isOutOfStock &&
        item.availableQuantity > 0 &&
        item.availableQuantity <= 3;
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
      child: Opacity(
        opacity: isOutOfStock ? 0.65 : 1.0,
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
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      item.imageUrl,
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
                    if (isOutOfStock)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: WoltColors.statusOffBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Разобрали',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: WoltColors.statusOffText,
                            ),
                          ),
                        ),
                      )
                    else if (isLowStock)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF4E5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Осталось ${item.availableQuantity} шт.',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB76E00),
                            ),
                          ),
                        ),
                      ),
                  ],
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
                    BlocBuilder<CartBloc, CartState>(
                      builder: (context, cartState) {
                        int qty = 0;
                        for (final ci in cartState.items) {
                          if (ci.foodItem.id == item.id) {
                            qty = ci.quantity;
                            break;
                          }
                        }
                        return Row(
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
                            if (isOutOfStock)
                              const SizedBox(height: 30)
                            else if (qty == 0)
                              InkWell(
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  context
                                      .read<CartBloc>()
                                      .add(AddFoodToCart(item));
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
                              )
                            else
                              Container(
                                height: 30,
                                decoration: BoxDecoration(
                                  color: WoltColors.primary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        context.read<CartBloc>().add(
                                              UpdateQuantity(item.id, qty - 1),
                                            );
                                      },
                                      child: const Padding(
                                        padding:
                                            EdgeInsets.symmetric(horizontal: 7),
                                        child: Icon(Icons.remove,
                                            color: Colors.white, size: 15),
                                      ),
                                    ),
                                    Text(
                                      '$qty',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    InkWell(
                                      onTap: qty >= item.availableQuantity
                                          ? null
                                          : () {
                                              HapticFeedback.selectionClick();
                                              context.read<CartBloc>().add(
                                                    AddFoodToCart(item),
                                                  );
                                            },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7),
                                        child: Icon(
                                          Icons.add,
                                          color: qty >= item.availableQuantity
                                              ? Colors.white54
                                              : Colors.white,
                                          size: 15,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
