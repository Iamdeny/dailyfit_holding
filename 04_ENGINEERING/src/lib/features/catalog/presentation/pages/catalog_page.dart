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
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../../orders/presentation/pages/order_tracking_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../bloc/catalog_bloc.dart';
import '../bloc/catalog_event.dart';
import '../bloc/catalog_state.dart';
import '../widgets/active_order_banner.dart';
import '../widgets/catalog_shimmer.dart';
import '../widgets/smart_header.dart';
import '../widgets/sticky_cart_bar.dart';
import '../widgets/wolt_market_widgets.dart';
import '../widgets/wolt_search_sheet.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> with WidgetsBindingObserver {
  String _selectedCat = 'Все';
  int _bottomTab = 0; // 0 - Главная, 2 - Профиль
  bool _isSearchOpen = false;
  CatalogBloc? _catalogBloc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    super.dispose();
  }

  void _openSearchOverlay() {
    HapticFeedback.mediumImpact();
    setState(() => _isSearchOpen = true);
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
        child: Stack(
          children: [
            Scaffold(
              backgroundColor: WoltColors.background,
              extendBody: true,
              appBar: _bottomTab == 0
                  ? AppBar(
                      backgroundColor: WoltColors.surface,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      title: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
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
                          icon: const Icon(
                            Icons.delivery_dining_outlined,
                            color: WoltColors.primary,
                          ),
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
                        BlocBuilder<CartBloc, CartState>(
                          builder: (context, state) {
                            return Stack(
                              alignment: Alignment.center,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.shopping_bag_outlined,
                                    color: WoltColors.textMain,
                                  ),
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
                    )
                  : null,
              body: _bottomTab == 2
                  ? const ProfilePage()
                  : BlocBuilder<CatalogBloc, CatalogState>(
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
                              context
                                  .read<CatalogBloc>()
                                  .add(LoadCatalogRequested());
                              context
                                  .read<DarkStoreBloc>()
                                  .add(const ResolveDarkStoreRequested());
                            },
                            child: ListView(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 110),
                              children: [
                                const SmartHeader(),
                                const SizedBox(height: 24),
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: WoltColors.surface,
                                    borderRadius: BorderRadius.circular(20),
                                    border:
                                        Border.all(color: WoltColors.border),
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: const BoxDecoration(
                                          color: WoltColors.primaryLight,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          icon,
                                          size: 42,
                                          color: WoltColors.primary,
                                        ),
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
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                          onPressed: () {
                                            context
                                                .read<CatalogBloc>()
                                                .add(LoadCatalogRequested());
                                            context.read<DarkStoreBloc>().add(
                                                const ResolveDarkStoreRequested());
                                          },
                                          icon: const Icon(Icons.refresh,
                                              size: 20),
                                          label: const Text(
                                            'Проверить снова',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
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
                            return _selectedCat == 'Все' ||
                                item.category.trim() == _selectedCat;
                          }).toList();

                          final hitItems = state.items
                              .where((i) =>
                                  i.isAvailable && i.availableQuantity > 0)
                              .take(6)
                              .toList();

                          return RefreshIndicator(
                            onRefresh: () async {
                              context
                                  .read<CatalogBloc>()
                                  .add(LoadCatalogRequested());
                              context
                                  .read<DarkStoreBloc>()
                                  .add(const ResolveDarkStoreRequested());
                            },
                            child: CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: [
                                SliverPadding(
                                  padding:
                                      EdgeInsets.fromLTRB(pad, pad, pad, 0),
                                  sliver: SliverToBoxAdapter(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const SmartHeader(),
                                        const Text(
                                          'Продукты',
                                          style: TextStyle(
                                            fontSize: 28,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.5,
                                            color: WoltColors.textMain,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        const ActiveOrderBanner(),
                                        WoltCategoryPills(
                                          allItems: state.items,
                                          selectedCategory: _selectedCat,
                                          onSelect: (cat) => setState(
                                              () => _selectedCat = cat),
                                        ),
                                        if (_selectedCat == 'Все' &&
                                            hitItems.length >= 2) ...[
                                          const Text(
                                            'Хиты даркстора',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: WoltColors.textMain,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          SizedBox(
                                            height: 224,
                                            child: ListView.separated(
                                              scrollDirection: Axis.horizontal,
                                              itemCount: hitItems.length,
                                              separatorBuilder: (ctx, idx) =>
                                                  const SizedBox(width: 10),
                                              itemBuilder: (ctx, idx) =>
                                                  SizedBox(
                                                width: 156,
                                                child: WoltProductCard(
                                                  item: hitItems[idx],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 18),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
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
                                    padding:
                                        EdgeInsets.fromLTRB(pad, pad, pad, 120),
                                    sliver: SliverToBoxAdapter(
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(32),
                                        decoration: BoxDecoration(
                                          color: WoltColors.surface,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                              color: WoltColors.border),
                                        ),
                                        child: const Center(
                                          child: Text(
                                            'В этом отделе пока нет товаров',
                                            style: TextStyle(
                                              color: WoltColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  SliverPadding(
                                    padding:
                                        EdgeInsets.fromLTRB(pad, 8, pad, 140),
                                    sliver: SliverGrid(
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: res.gridCrossAxisCount,
                                        childAspectRatio: 0.72,
                                        crossAxisSpacing: res.padding(12),
                                        mainAxisSpacing: res.padding(12),
                                      ),
                                      delegate: SliverChildBuilderDelegate(
                                        (context, index) => WoltProductCard(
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
              bottomNavigationBar: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_bottomTab == 0)
                      BlocBuilder<CatalogBloc, CatalogState>(
                        builder: (context, catState) {
                          if (catState is CatalogError) {
                            return const SizedBox.shrink();
                          }
                          return const StickyCartBar();
                        },
                      ),
// Парящая навигационная пилюля 1-в-1 как на скриншоте Wolt
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildFloatingCircleTab(
                            icon: Icons.home_outlined,
                            activeIcon: Icons.home_rounded,
                            isSelected: _bottomTab == 0 && !_isSearchOpen,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _isSearchOpen = false;
                                _bottomTab = 0;
                              });
                            },
                          ),
                          const SizedBox(width: 10),
// Центральная овальная плашка «Поиск» как у Wolt
                          Expanded(
                            child: Material(
                              color: WoltColors.surface,
                              elevation: 6,
                              shadowColor: Colors.black.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(28),
                              child: InkWell(
                                onTap: _openSearchOverlay,
                                borderRadius: BorderRadius.circular(28),
                                child: Container(
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(
                                      color: WoltColors.border,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.manage_search_rounded,
                                        size: 24,
                                        color: WoltColors.textMain,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Поиск',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: WoltColors.textMain,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _buildFloatingCircleTab(
                            icon: Icons.person_outline_rounded,
                            activeIcon: Icons.person_rounded,
                            isSelected: _bottomTab == 2 && !_isSearchOpen,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _isSearchOpen = false;
                                _bottomTab = 2;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isSearchOpen)
              WoltSearchOverlay(
                onClose: () => setState(() => _isSearchOpen = false),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingCircleTab({
    required IconData icon,
    required IconData activeIcon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isSelected ? WoltColors.primaryLight : WoltColors.surface,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      shape: CircleBorder(
        side: BorderSide(
          color: isSelected ? WoltColors.primary : WoltColors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(
            isSelected ? activeIcon : icon,
            size: 24,
            color: isSelected ? WoltColors.primary : WoltColors.textMain,
          ),
        ),
      ),
    );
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
