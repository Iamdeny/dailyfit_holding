import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import '../widgets/inline_stock_field.dart';
import '../widgets/product_dialogs.dart';
import '../widgets/product_editor_drawer.dart';

class WoltCatalogTab extends StatefulWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;
  final String? selectedStoreId;
  final ValueChanged<String> onSelectStore;

  const WoltCatalogTab({
    super.key,
    required this.api,
    required this.stores,
    required this.selectedStoreId,
    required this.onSelectStore,
  });

  @override
  State<WoltCatalogTab> createState() => WoltCatalogTabState();
}

class WoltCatalogTabState extends State<WoltCatalogTab> {
  List<AdminProductModel> products = [];
  bool isLoading = true;
  String searchQuery = '';
  String selectedCategory = 'Все';
  AdminProductModel? editingProduct;

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  @override
  void didUpdateWidget(covariant WoltCatalogTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedStoreId != widget.selectedStoreId) {
      editingProduct = null;
      loadProducts();
    }
  }

  Future<void> loadProducts() async {
    if (widget.selectedStoreId == null) return;
    setState(() => isLoading = true);
    try {
      final list = await widget.api.fetchProducts(widget.selectedStoreId!);
      setState(() {
        products = list;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  Future<void> toggleProductVisibility(AdminProductModel p, bool active) async {
    try {
      await widget.api.updateProduct(AdminProductModel(
        id: p.id,
        externalId: p.externalId,
        barcode: p.barcode,
        name: p.name,
        description: p.description,
        category: p.category,
        price: p.price,
        imageUrl: p.imageUrl,
        quantity: p.quantity,
        isActive: active,
      ));
      await loadProducts();
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              active
                  ? '«${p.name}» снова виден в каталоге'
                  : '«${p.name}» скрыт с витрины',
            ),
            backgroundColor:
                active ? WoltColors.statusReadyText : WoltColors.textMain,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> setStopListStatus(
    AdminProductModel p, {
    required bool stop,
  }) async {
    final targetQty = stop ? 0 : 10;
    try {
      await widget.api.setInventory(widget.selectedStoreId!, p.id, targetQty);
      setState(() => p.quantity = targetQty);
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              stop
                  ? '«${p.name}» поставлен на стоп (0 шт)'
                  : '«${p.name}» снят со стопа (+$targetQty шт)',
            ),
            backgroundColor:
                stop ? WoltColors.statusOffText : WoltColors.statusReadyText,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  int get zeroStockCount => products.where((p) => p.quantity == 0).length;
  int get hiddenCount => products.where((p) => !p.isActive).length;

  List<String> get categories {
    final set = <String>{
      'Все',
      'В стопе ($zeroStockCount)',
      'Скрытые ($hiddenCount)',
    };
    for (final p in products) {
      if (p.category.isNotEmpty) set.add(p.category);
    }
    return set.toList();
  }

  List<AdminProductModel> get filteredProducts {
    return products.where((p) {
      final matchesSearch = searchQuery.isEmpty ||
          p.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
          p.externalId.toLowerCase().contains(searchQuery.toLowerCase()) ||
          p.barcode.toLowerCase().contains(searchQuery.toLowerCase());

      if (!matchesSearch) return false;
      if (selectedCategory == 'Все') return true;
      if (selectedCategory.startsWith('В стопе')) return p.quantity == 0;
      if (selectedCategory.startsWith('Скрытые')) return !p.isActive;
      return p.category == selectedCategory;
    }).toList();
  }

  Future<void> saveInlineQty(AdminProductModel p, String rawValue) async {
    final parsed = int.tryParse(rawValue.trim());
    if (parsed == null || parsed < 0 || parsed == p.quantity) return;
    try {
      await widget.api.setInventory(widget.selectedStoreId!, p.id, parsed);
      setState(() => p.quantity = parsed);
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Остаток «${p.name}» обновлен: $parsed шт'),
            backgroundColor: WoltColors.statusReadyText,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleList = filteredProducts;

    return Row(
      children: [
        Expanded(
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: WoltColors.surface,
              surfaceTintColor: Colors.transparent,
              title: Row(
                children: [
                  const Text(
                    'Склад:',
                    style: TextStyle(
                      fontSize: 16,
                      color: WoltColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: widget.selectedStoreId,
                    underline: const SizedBox(),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: WoltColors.textMain,
                    ),
                    items: widget.stores
                        .map((s) =>
                            DropdownMenuItem(value: s.id, child: Text(s.name)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) widget.onSelectStore(v);
                    },
                  ),
                ],
              ),
              actions: [
                OutlinedButton.icon(
                  onPressed: () => ProductDialogs.showBulkCsvDialog(
                    context: context,
                    api: widget.api,
                    storeId: widget.selectedStoreId,
                    onSuccess: loadProducts,
                  ),
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text('Импорт CSV / 1С'),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: WoltColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => ProductDialogs.showNewProductDialog(
                      context: context,
                      api: widget.api,
                      storeId: widget.selectedStoreId,
                      onSuccess: loadProducts,
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Добавить товар'),
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                Container(
                  color: WoltColors.surface,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        onChanged: (v) => setState(() => searchQuery = v),
                        decoration: InputDecoration(
                          hintText:
                              'Поиск по названию, штрихкоду или артикулу 1С...',
                          prefixIcon: const Icon(
                            Icons.search,
                            color: WoltColors.textSecondary,
                          ),
                          filled: true,
                          fillColor: WoltColors.background,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 0,
                            horizontal: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: categories.map((cat) {
                            final selected = cat.startsWith('В стопе')
                                ? selectedCategory.startsWith('В стопе')
                                : cat.startsWith('Скрытые')
                                    ? selectedCategory.startsWith('Скрытые')
                                    : selectedCategory == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat),
                                selected: selected,
                                selectedColor: WoltColors.primary,
                                labelStyle: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : WoltColors.textMain,
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) =>
                                    setState(() => selectedCategory = cat),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: WoltColors.border),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                  color: WoltColors.background,
                  child: const Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          'ТОВАР И КАТЕГОРИЯ',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'ЦЕНА',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 64,
                        child: Text(
                          'ВИТРИНА',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 118,
                        child: Text(
                          'СТОП-ЛИСТ',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: Text(
                          'ОСТАТОК (ШТ)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                      ),
                      SizedBox(width: 40),
                    ],
                  ),
                ),
                Expanded(
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          itemCount: visibleList.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final p = visibleList[index];
                            final isSelected = editingProduct?.id == p.id;
                            final isStopped = p.quantity == 0;

                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(() => editingProduct = p),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? WoltColors.primary
                                        : WoltColors.border,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: _buildProductTitle(p, isStopped),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        '${p.price.toStringAsFixed(0)} ₽',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Tooltip(
                                      message: p.isActive
                                          ? 'Виден на витрине (нажмите, чтобы скрыть)'
                                          : 'Скрыт с витрины (нажмите, чтобы показать)',
                                      child: Switch(
                                        value: p.isActive,
                                        activeThumbColor: WoltColors.primary,
                                        onChanged: (val) =>
                                            toggleProductVisibility(p, val),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 110,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: isStopped
                                              ? WoltColors.statusReadyText
                                              : WoltColors.statusOffText,
                                          side: BorderSide(
                                            color: isStopped
                                                ? WoltColors.statusReadyText
                                                : WoltColors.statusOffText,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        onPressed: () => setStopListStatus(
                                          p,
                                          stop: !isStopped,
                                        ),
                                        child: Text(
                                          isStopped ? 'Вернуть' : 'На стоп',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 120,
                                      child: InlineStockField(
                                        key: ValueKey('${p.id}-${p.quantity}'),
                                        initialQty: p.quantity,
                                        onSubmitted: (val) =>
                                            saveInlineQty(p, val),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.chevron_right,
                                        color: WoltColors.textSecondary,
                                      ),
                                      onPressed: () =>
                                          setState(() => editingProduct = p),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        if (editingProduct != null) ...[
          const VerticalDivider(width: 1, color: WoltColors.border),
          SizedBox(
            width: 380,
            child: ProductEditorDrawer(
              key: ValueKey(editingProduct!.id),
              product: editingProduct!,
              onClose: () => setState(() => editingProduct = null),
              onSave: (updated) async {
                await widget.api.updateProduct(updated);
                if (updated.quantity != editingProduct!.quantity &&
                    widget.selectedStoreId != null) {
                  await widget.api.setInventory(
                    widget.selectedStoreId!,
                    updated.id,
                    updated.quantity,
                  );
                }
                setState(() => editingProduct = null);
                await loadProducts();
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildProductTitle(AdminProductModel p, bool isStopped) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: WoltColors.background,
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: p.imageUrl.isNotEmpty
              ? Image.network(
                  p.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, stack) => const Icon(
                    Icons.fastfood_outlined,
                    color: WoltColors.textSecondary,
                  ),
                )
              : const Icon(
                  Icons.fastfood_outlined,
                  color: WoltColors.textSecondary,
                ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      p.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: p.isActive && !isStopped
                            ? WoltColors.textMain
                            : WoltColors.textSecondary,
                      ),
                    ),
                  ),
                  if (isStopped) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'В стопе',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFB76E00),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (!p.isActive) ...[
                    const SizedBox(width: 8),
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
                        'Скрыт',
                        style: TextStyle(
                          fontSize: 11,
                          color: WoltColors.statusOffText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '${p.category.isEmpty ? "Без категории" : p.category}${p.externalId.isNotEmpty ? " • 1С: ${p.externalId}" : ""}',
                style: const TextStyle(
                  fontSize: 12,
                  color: WoltColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
