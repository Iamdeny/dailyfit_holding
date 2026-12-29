import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../domain/models/food_item.dart';
import '../widgets/sticky_cart_bar.dart';
import '../widgets/wolt_market_widgets.dart';

class SeverokatSubTile {
  final String title;
  final String categoryName;
  final String? keywordFilter;
  final String imageUrl;
  final IconData fallbackIcon;
  final Color accentColor;

  const SeverokatSubTile({
    required this.title,
    required this.categoryName,
    this.keywordFilter,
    required this.imageUrl,
    required this.fallbackIcon,
    required this.accentColor,
  });
}

class SeverokatSection {
  final String title;
  final String categoryName;
  final List<SeverokatSubTile> tiles;

  const SeverokatSection({
    required this.title,
    required this.categoryName,
    required this.tiles,
  });
}

class SeverokatShowcaseSliver extends StatelessWidget {
  final List<FoodItem> allItems;

  const SeverokatShowcaseSliver({
    super.key,
    required this.allItems,
  });

  static const List<SeverokatSection> _sections = [
    SeverokatSection(
      title: 'Выгодно и вкусно',
      categoryName: 'Акции',
      tiles: [
        SeverokatSubTile(
          title: 'Акции и скидки',
          categoryName: 'Акции',
          imageUrl: '',
          fallbackIcon: Icons.local_offer_rounded,
          accentColor: Color(0xFFE11D48),
        ),
        SeverokatSubTile(
          title: 'Выгодная полка',
          categoryName: 'Выгодная полка',
          imageUrl: '',
          fallbackIcon: Icons.savings_rounded,
          accentColor: Color(0xFF059669),
        ),
        SeverokatSubTile(
          title: 'Хиты Североката',
          categoryName: 'Готовая еда',
          imageUrl: '',
          fallbackIcon: Icons.local_fire_department_rounded,
          accentColor: Color(0xFFEA580C),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Готовая еда',
      categoryName: 'Готовая еда',
      tiles: [
        SeverokatSubTile(
          title: 'Вся готовая еда',
          categoryName: 'Готовая еда',
          imageUrl: '',
          fallbackIcon: Icons.lunch_dining_rounded,
          accentColor: Color(0xFFEA580C),
        ),
        SeverokatSubTile(
          title: 'Бургеры и сэндвичи',
          categoryName: 'Готовая еда',
          keywordFilter: 'бургер|сэндвич',
          imageUrl: '',
          fallbackIcon: Icons.fastfood_rounded,
          accentColor: Color(0xFFD97706),
        ),
        SeverokatSubTile(
          title: 'Пицца и паста',
          categoryName: 'Готовая еда',
          keywordFilter: 'пицца|паста',
          imageUrl: '',
          fallbackIcon: Icons.local_pizza_rounded,
          accentColor: Color(0xFFDC2626),
        ),
        SeverokatSubTile(
          title: 'Салаты и поке',
          categoryName: 'Готовая еда',
          keywordFilter: 'салат|поке|ролл',
          imageUrl: '',
          fallbackIcon: Icons.ramen_dining_rounded,
          accentColor: Color(0xFF16A34A),
        ),
        SeverokatSubTile(
          title: 'Блины и сырники',
          categoryName: 'Готовая еда',
          keywordFilter: 'блин|сырник|котлет',
          imageUrl: '',
          fallbackIcon: Icons.breakfast_dining_rounded,
          accentColor: Color(0xFFB45309),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Овощи и фрукты',
      categoryName: 'Овощи и фрукты',
      tiles: [
        SeverokatSubTile(
          title: 'Все овощи и фрукты',
          categoryName: 'Овощи и фрукты',
          imageUrl: '',
          fallbackIcon: Icons.eco_rounded,
          accentColor: Color(0xFF16A34A),
        ),
        SeverokatSubTile(
          title: 'Фрукты и цитрусы',
          categoryName: 'Овощи и фрукты',
          keywordFilter: 'яблок|банан|апельсин',
          imageUrl: '',
          fallbackIcon: Icons.apple_rounded,
          accentColor: Color(0xFFDC2626),
        ),
        SeverokatSubTile(
          title: 'Овощи и зелень',
          categoryName: 'Овощи и фрукты',
          keywordFilter: 'томат|огур|картоф|морков|лук|перец|зелен',
          imageUrl: '',
          fallbackIcon: Icons.grass_rounded,
          accentColor: Color(0xFF15803D),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Молоко, яйца, сыр',
      categoryName: 'Молоко, яйца, сыр',
      tiles: [
        SeverokatSubTile(
          title: 'Молоко и кефир',
          categoryName: 'Молоко, яйца, сыр',
          keywordFilter: 'молок|кефир|ряженк',
          imageUrl: '',
          fallbackIcon: Icons.local_drink_rounded,
          accentColor: Color(0xFF0284C7),
        ),
        SeverokatSubTile(
          title: 'Сыры',
          categoryName: 'Молоко, яйца, сыр',
          keywordFilter: 'сыр|моцарелл',
          imageUrl: '',
          fallbackIcon: Icons.breakfast_dining_rounded,
          accentColor: Color(0xFFD97706),
        ),
        SeverokatSubTile(
          title: 'Творог, яйца и масло',
          categoryName: 'Молоко, яйца, сыр',
          keywordFilter: 'творог|сметан|яйц|масл',
          imageUrl: '',
          fallbackIcon: Icons.egg_alt_rounded,
          accentColor: Color(0xFF0369A1),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Хлеб и выпечка',
      categoryName: 'Хлеб и выпечка',
      tiles: [
        SeverokatSubTile(
          title: 'Хлеб и батоны',
          categoryName: 'Хлеб и выпечка',
          keywordFilter: 'хлеб|батон|багет',
          imageUrl: '',
          fallbackIcon: Icons.bakery_dining_rounded,
          accentColor: Color(0xFFB45309),
        ),
        SeverokatSubTile(
          title: 'Свежая выпечка',
          categoryName: 'Хлеб и выпечка',
          keywordFilter: 'круассан|булочк|слойк',
          imageUrl: '',
          fallbackIcon: Icons.bakery_dining_outlined,
          accentColor: Color(0xFFD97706),
        ),
        SeverokatSubTile(
          title: 'Лаваш и лепёшки',
          categoryName: 'Хлеб и выпечка',
          keywordFilter: 'лаваш|лепёш',
          imageUrl: '',
          fallbackIcon: Icons.flatware_rounded,
          accentColor: Color(0xFF92400E),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Мясо и рыба',
      categoryName: 'Мясо и рыба',
      tiles: [
        SeverokatSubTile(
          title: 'Мясо и птица',
          categoryName: 'Мясо и рыба',
          keywordFilter: 'цыпл|говядин|фарш|котлет',
          imageUrl: '',
          fallbackIcon: Icons.kebab_dining_rounded,
          accentColor: Color(0xFFBE123C),
        ),
        SeverokatSubTile(
          title: 'Рыба и морепродукты',
          categoryName: 'Мясо и рыба',
          keywordFilter: 'лосос|омул|форел',
          imageUrl: '',
          fallbackIcon: Icons.set_meal_rounded,
          accentColor: Color(0xFF0284C7),
        ),
        SeverokatSubTile(
          title: 'Колбасы и сосиски',
          categoryName: 'Мясо и рыба',
          keywordFilter: 'сосиск|грудинк',
          imageUrl: '',
          fallbackIcon: Icons.restaurant_rounded,
          accentColor: Color(0xFFE11D48),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Заморозка',
      categoryName: 'Заморозка',
      tiles: [
        SeverokatSubTile(
          title: 'Пельмени и вареники',
          categoryName: 'Заморозка',
          keywordFilter: 'пельмен|вареник',
          imageUrl: '',
          fallbackIcon: Icons.rice_bowl_rounded,
          accentColor: Color(0xFF2563EB),
        ),
        SeverokatSubTile(
          title: 'Овощи, ягоды и пицца',
          categoryName: 'Заморозка',
          keywordFilter: 'броккол|смесь|ягод|пицц|котлет|наггетс|креветк',
          imageUrl: '',
          fallbackIcon: Icons.ac_unit_rounded,
          accentColor: Color(0xFF0284C7),
        ),
        SeverokatSubTile(
          title: 'Мороженое',
          categoryName: 'Заморозка',
          keywordFilter: 'морожен|пломбир',
          imageUrl: '',
          fallbackIcon: Icons.icecream_rounded,
          accentColor: Color(0xFF7C3AED),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Вода и напитки',
      categoryName: 'Вода и напитки',
      tiles: [
        SeverokatSubTile(
          title: 'Вода',
          categoryName: 'Вода и напитки',
          keywordFilter: 'вода',
          imageUrl: '',
          fallbackIcon: Icons.water_drop_rounded,
          accentColor: Color(0xFF0284C7),
        ),
        SeverokatSubTile(
          title: 'Соки и морсы',
          categoryName: 'Вода и напитки',
          keywordFilter: 'сок|морс|нектар',
          imageUrl: '',
          fallbackIcon: Icons.local_bar_rounded,
          accentColor: Color(0xFFEA580C),
        ),
        SeverokatSubTile(
          title: 'Кола, лимонады и чай',
          categoryName: 'Вода и напитки',
          keywordFilter: 'лимонад|кола|чай|квас|энергет',
          imageUrl: '',
          fallbackIcon: Icons.local_drink_rounded,
          accentColor: Color(0xFF7C3AED),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Сладкое',
      categoryName: 'Сладкое',
      tiles: [
        SeverokatSubTile(
          title: 'Шоколад и конфеты',
          categoryName: 'Сладкое',
          keywordFilter: 'шоколад|конфет|паста',
          imageUrl: '',
          fallbackIcon: Icons.cake_rounded,
          accentColor: Color(0xFF78350F),
        ),
        SeverokatSubTile(
          title: 'Печенье, вафли и пряники',
          categoryName: 'Сладкое',
          keywordFilter: 'печень|вафл|пряник',
          imageUrl: '',
          fallbackIcon: Icons.cookie_rounded,
          accentColor: Color(0xFFD97706),
        ),
        SeverokatSubTile(
          title: 'Торты, зефир и мармелад',
          categoryName: 'Сладкое',
          keywordFilter: 'пирожн|зефир|пастил|мармелад',
          imageUrl: '',
          fallbackIcon: Icons.favorite_rounded,
          accentColor: Color(0xFFDB2777),
        ),
      ],
    ),
    SeverokatSection(
      title: 'Снеки и бакалея',
      categoryName: 'Бакалея',
      tiles: [
        SeverokatSubTile(
          title: 'Чипсы и орехи',
          categoryName: 'Снеки',
          imageUrl: '',
          fallbackIcon: Icons.tapas_rounded,
          accentColor: Color(0xFFCA8A04),
        ),
        SeverokatSubTile(
          title: 'Крупы и макароны',
          categoryName: 'Бакалея',
          keywordFilter: 'макарон|рис|греч|овсян',
          imageUrl: '',
          fallbackIcon: Icons.kitchen_rounded,
          accentColor: Color(0xFF4F46E5),
        ),
        SeverokatSubTile(
          title: 'Соусы, консервы и кофе',
          categoryName: 'Бакалея',
          keywordFilter: 'кетчуп|майонез|горош|кукуруз|тушён|кофе|чай|соус',
          imageUrl: '',
          fallbackIcon: Icons.coffee_rounded,
          accentColor: Color(0xFF6D28D9),
        ),
      ],
    ),
  ];
  void _openSectionScreen(
    BuildContext context,
    SeverokatSection section,
    SeverokatSubTile initialTile,
  ) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SeverokatCategoryScreen(
          section: section,
          initialTile: initialTile,
          allItems: allItems,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = Responsive(context);
    final pad = res.padding(16.0);
    final crossAxisCount = res.gridCrossAxisCount >= 4 ? 6 : 3;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(pad, 6, pad, 140),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final section = _sections[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: WoltColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      childAspectRatio: 0.86,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: section.tiles.length,
                    itemBuilder: (context, tileIdx) {
                      final tile = section.tiles[tileIdx];
                      return _SeverokatCategoryCard(
                        tile: tile,
                        onTap: () => _openSectionScreen(context, section, tile),
                      );
                    },
                  ),
                ],
              ),
            );
          },
          childCount: _sections.length,
        ),
      ),
    );
  }
}

class _SeverokatCategoryCard extends StatelessWidget {
  final SeverokatSubTile tile;
  final VoidCallback onTap;
  const _SeverokatCategoryCard({
    required this.tile,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF3F4F6),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: tile.accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: tile.imageUrl.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          tile.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                            tile.fallbackIcon,
                            size: 30,
                            color: tile.accentColor,
                          ),
                        ),
                      )
                    : Icon(
                        tile.fallbackIcon,
                        size: 30,
                        color: tile.accentColor,
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
              child: Text(
                tile.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  color: WoltColors.textMain,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SeverokatCategoryScreen extends StatefulWidget {
  final SeverokatSection section;
  final SeverokatSubTile initialTile;
  final List<FoodItem> allItems;
  const SeverokatCategoryScreen({
    super.key,
    required this.section,
    required this.initialTile,
    required this.allItems,
  });
  @override
  State<SeverokatCategoryScreen> createState() =>
      _SeverokatCategoryScreenState();
}

class _SeverokatCategoryScreenState extends State<SeverokatCategoryScreen> {
  late SeverokatSubTile _activeTile;
  @override
  void initState() {
    super.initState();
    _activeTile = widget.initialTile;
  }

  List<FoodItem> get _filteredProducts {
    final byCat = widget.allItems
        .where((i) => i.category.trim() == _activeTile.categoryName)
        .toList();
    final kw = _activeTile.keywordFilter;
    if (kw == null || kw.isEmpty) return byCat;
    final patterns = kw.split('|');
    final matched = byCat.where((item) {
      final lower = item.name.toLowerCase();
      return patterns.any((p) => lower.contains(p));
    }).toList();
    return matched.isNotEmpty ? matched : byCat;
  }

  @override
  Widget build(BuildContext context) {
    final res = Responsive(context);
    final pad = res.padding(16.0);
    final items = _filteredProducts;
    return Scaffold(
      backgroundColor: WoltColors.background,
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.section.title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: WoltColors.textMain,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: WoltColors.surface,
            height: 48,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: pad, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: widget.section.tiles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final tile = widget.section.tiles[idx];
                final isSelected = tile.title == _activeTile.title;
                return ChoiceChip(
                  label: Text(tile.title),
                  selected: isSelected,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _activeTile = tile);
                  },
                  selectedColor: WoltColors.textMain,
                  backgroundColor: const Color(0xFFF3F4F6),
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : WoltColors.textMain,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide.none,
                  ),
                  showCheckmark: false,
                );
              },
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: EdgeInsets.fromLTRB(pad, 12, pad, 120),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: res.gridCrossAxisCount,
                childAspectRatio: 0.72,
                crossAxisSpacing: res.padding(12),
                mainAxisSpacing: res.padding(12),
              ),
              itemCount: items.length,
              itemBuilder: (context, index) =>
                  WoltProductCard(item: items[index]),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const SafeArea(
        top: false,
        child: StickyCartBar(),
      ),
    );
  }
}
