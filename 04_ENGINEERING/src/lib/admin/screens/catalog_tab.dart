import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';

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

  Future<void> toggleProductSnooze(AdminProductModel p, bool active) async {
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
                  ? '«${p.name}» возвращен на витрину'
                  : '«${p.name}» поставлен на паузу (в стоп)',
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

  int get zeroStockCount => products.where((p) => p.quantity == 0).length;
  int get hiddenCount => products.where((p) => !p.isActive).length;

  List<String> get categories {
    final set = <String>{
      'Все',
      'В стопе ($zeroStockCount)',
      'Скрытые ($hiddenCount)'
    };
    for (final p in products) {
      if (p.category.isNotEmpty) {
        set.add(p.category);
      }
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

  void openNewProductDialog() {
    final extCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Продукты');
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '20');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Новая позиция в меню',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: extCtrl,
                  decoration: InputDecoration(
                      labelText: 'Артикул 1С (необязательно)',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
              const SizedBox(height: 12),
              TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                      labelText: 'Название товара',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
              const SizedBox(height: 12),
              TextField(
                  controller: catCtrl,
                  decoration: InputDecoration(
                      labelText: 'Категория',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: priceCtrl,
                          decoration: InputDecoration(
                              labelText: 'Цена (₽)',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12))))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: TextField(
                          controller: qtyCtrl,
                          decoration: InputDecoration(
                              labelText: 'Остаток (шт)',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12))))),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: WoltColors.primary,
                foregroundColor: Colors.white),
            onPressed: () async {
              if (widget.selectedStoreId == null ||
                  nameCtrl.text.trim().isEmpty) {
                return;
              }
              await widget.api.bulkSync(widget.selectedStoreId!, [
                {
                  'external_id': extCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'category': catCtrl.text.trim(),
                  'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                  'quantity': int.tryParse(qtyCtrl.text.trim()) ?? 0,
                }
              ]);
              if (ctx.mounted) Navigator.pop(ctx);
              await loadProducts();
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }

  void openBulkCsvDialog() {
    final csvCtrl = TextEditingController(
      text:
          '1C-201;Сыр Голландский 200г;Сыры;280;15\n1C-202;Яблоки Гала 1кг;Фрукты;190;30',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Массовый импорт (CSV / 1С)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Формат: Артикул_1С;Название;Категория;Цена;Остаток',
                  style:
                      TextStyle(fontSize: 13, color: WoltColors.textSecondary)),
              const SizedBox(height: 12),
              TextField(
                  controller: csvCtrl,
                  maxLines: 8,
                  decoration: InputDecoration(
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)))),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: WoltColors.primary,
                foregroundColor: Colors.white),
            onPressed: () async {
              if (widget.selectedStoreId == null) return;
              final items = <Map<String, dynamic>>[];
              for (final line in csvCtrl.text.split('\n')) {
                final parts = line.split(';');
                if (parts.length >= 4) {
                  items.add({
                    'external_id': parts[0].trim(),
                    'name': parts[1].trim(),
                    'category': parts[2].trim(),
                    'price':
                        double.tryParse(parts[3].trim().replaceAll(',', '.')) ??
                            0,
                    if (parts.length >= 5)
                      'quantity': int.tryParse(parts[4].trim()) ?? 0,
                  });
                }
              }
              if (items.isNotEmpty) {
                final count =
                    await widget.api.bulkSync(widget.selectedStoreId!, items);
                if (ctx.mounted) Navigator.pop(ctx);
                await loadProducts();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Синхронизировано: $count')));
                }
              }
            },
            child: const Text('Загрузить'),
          ),
        ],
      ),
    );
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
                  const Text('Склад:',
                      style: TextStyle(
                          fontSize: 16, color: WoltColors.textSecondary)),
                  const SizedBox(width: 10),
                  DropdownButton<String>(
                    value: widget.selectedStoreId,
                    underline: const SizedBox(),
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: WoltColors.textMain),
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
                    onPressed: openBulkCsvDialog,
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Импорт CSV / 1С')),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: WoltColors.primary,
                        foregroundColor: Colors.white),
                    onPressed: openNewProductDialog,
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
                          prefixIcon: const Icon(Icons.search,
                              color: WoltColors.textSecondary),
                          filled: true,
                          fillColor: WoltColors.background,
                          contentPadding: const EdgeInsets.symmetric(
                              vertical: 0, horizontal: 16),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none),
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
                                    fontWeight: FontWeight.w600),
                                onSelected: (val) =>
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
                          child: Text('ТОВАР И КАТЕГОРИЯ',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textSecondary))),
                      Expanded(
                          flex: 2,
                          child: Text('ЦЕНА',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textSecondary))),
                      SizedBox(width: 68),
                      SizedBox(
                          width: 130,
                          child: Text('ОСТАТОК (ШТ)',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textSecondary))),
                      SizedBox(width: 40),
                    ],
                  ),
                ),
                Expanded(
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          itemCount: visibleList.length,
                          separatorBuilder: (ctx, idx) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final p = visibleList[index];
                            final isSelected = editingProduct?.id == p.id;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(() => editingProduct = p),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: isSelected
                                          ? WoltColors.primary
                                          : WoltColors.border,
                                      width: isSelected ? 2 : 1),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                                color: WoltColors.background,
                                                borderRadius:
                                                    BorderRadius.circular(10)),
                                            clipBehavior: Clip.antiAlias,
                                            child: p.imageUrl.isNotEmpty
                                                ? Image.network(p.imageUrl,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (c, e, s) =>
                                                        const Icon(
                                                            Icons
                                                                .fastfood_outlined,
                                                            color: WoltColors
                                                                .textSecondary))
                                                : const Icon(
                                                    Icons.fastfood_outlined,
                                                    color: WoltColors
                                                        .textSecondary),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        p.name,
                                                        style: TextStyle(
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: p.isActive
                                                              ? WoltColors
                                                                  .textMain
                                                              : WoltColors
                                                                  .textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                    if (!p.isActive) ...[
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 8,
                                                                vertical: 2),
                                                        decoration: BoxDecoration(
                                                            color: WoltColors
                                                                .statusOffBg,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        6)),
                                                        child: const Text(
                                                            'Скрыт',
                                                            style: TextStyle(
                                                                fontSize: 11,
                                                                color: WoltColors
                                                                    .statusOffText,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600)),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  '${p.category.isEmpty ? "Без категории" : p.category}${p.externalId.isNotEmpty ? " • 1С: ${p.externalId}" : ""}',
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      color: WoltColors
                                                          .textSecondary),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                          '${p.price.toStringAsFixed(0)} ₽',
                                          style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600)),
                                    ),
                                    Tooltip(
                                      message: p.isActive
                                          ? 'Активен на витрине (нажмите, чтобы скрыть)'
                                          : 'На паузе (нажмите, чтобы вернуть)',
                                      child: Switch(
                                        value: p.isActive,
                                        activeThumbColor: WoltColors.primary,
                                        onChanged: (val) =>
                                            toggleProductSnooze(p, val),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 130,
                                      child: InlineStockField(
                                        key: ValueKey('${p.id}-${p.quantity}'),
                                        initialQty: p.quantity,
                                        onSubmitted: (val) =>
                                            saveInlineQty(p, val),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.chevron_right,
                                          color: WoltColors.textSecondary),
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
                setState(() => editingProduct = null);
                await loadProducts();
              },
            ),
          ),
        ],
      ],
    );
  }
}

class InlineStockField extends StatefulWidget {
  final int initialQty;
  final ValueChanged onSubmitted;
  const InlineStockField(
      {super.key, required this.initialQty, required this.onSubmitted});
  @override
  State<InlineStockField> createState() => InlineStockFieldState();
}

class InlineStockFieldState extends State<InlineStockField> {
  late final TextEditingController ctrl;
  late final FocusNode focusNode;
  @override
  void initState() {
    super.initState();
    ctrl = TextEditingController(text: widget.initialQty.toString());
    focusNode = FocusNode();
    focusNode.addListener(() {
      if (!focusNode.hasFocus) {
        widget.onSubmitted(ctrl.text);
      }
    });
  }

  @override
  void didUpdateWidget(covariant InlineStockField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQty != widget.initialQty) {
      ctrl.text = widget.initialQty.toString();
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isZero = widget.initialQty == 0;
    return SizedBox(
      height: 38,
      child: TextField(
        controller: ctrl,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 15,
          color: isZero ? WoltColors.statusOffText : WoltColors.textMain,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: isZero ? WoltColors.statusOffBg : WoltColors.background,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          suffixText: 'шт',
          suffixStyle:
              const TextStyle(fontSize: 12, color: WoltColors.textSecondary),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color:
                      isZero ? WoltColors.statusOffText : WoltColors.border)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color: isZero
                      ? WoltColors.statusOffText.withValues(alpha: 0.4)
                      : WoltColors.border)),
        ),
        onSubmitted: widget.onSubmitted,
      ),
    );
  }
}

class ProductEditorDrawer extends StatefulWidget {
  final AdminProductModel product;
  final VoidCallback onClose;
  final Future<void> Function(AdminProductModel) onSave;
  const ProductEditorDrawer(
      {super.key,
      required this.product,
      required this.onClose,
      required this.onSave});
  @override
  State<ProductEditorDrawer> createState() => ProductEditorDrawerState();
}

class ProductEditorDrawerState extends State<ProductEditorDrawer> {
  late final TextEditingController nameCtrl;
  late final TextEditingController descCtrl;
  late final TextEditingController catCtrl;
  late final TextEditingController priceCtrl;
  late final TextEditingController extCtrl;
  late final TextEditingController barcodeCtrl;
  late final TextEditingController imgCtrl;
  late bool isActive;
  bool isSaving = false;
  String? errorMessage;
  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.product.name);
    descCtrl = TextEditingController(text: widget.product.description);
    catCtrl = TextEditingController(text: widget.product.category);
    priceCtrl =
        TextEditingController(text: widget.product.price.toStringAsFixed(0));
    extCtrl = TextEditingController(text: widget.product.externalId);
    barcodeCtrl = TextEditingController(text: widget.product.barcode);
    imgCtrl = TextEditingController(text: widget.product.imageUrl);
    isActive = widget.product.isActive;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WoltColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Редактирование товара',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                IconButton(
                    icon: const Icon(Icons.close), onPressed: widget.onClose),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                        labelText: 'Название',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: catCtrl,
                    decoration: InputDecoration(
                        labelText: 'Категория',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: 'Цена (₽)',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                        labelText: 'Описание / вес',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: imgCtrl,
                    decoration: InputDecoration(
                        labelText: 'Ссылка на фото (URL)',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: extCtrl,
                            decoration: InputDecoration(
                                labelText: 'Артикул 1С',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: TextField(
                            controller: barcodeCtrl,
                            decoration: InputDecoration(
                                labelText: 'Штрихкод',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Показывать на витрине'),
                  activeThumbColor: WoltColors.primary,
                  value: isActive,
                  onChanged: (v) => setState(() => isActive = v),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: WoltColors.border))),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: WoltColors.statusOffBg,
                        borderRadius: BorderRadius.circular(10)),
                    child: Text(errorMessage!,
                        style: const TextStyle(
                            color: WoltColors.statusOffText,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: WoltColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    onPressed: isSaving
                        ? null
                        : () async {
                            setState(() {
                              isSaving = true;
                              errorMessage = null;
                            });
                            try {
                              await widget.onSave(AdminProductModel(
                                id: widget.product.id,
                                externalId: extCtrl.text.trim(),
                                barcode: barcodeCtrl.text.trim(),
                                name: nameCtrl.text.trim(),
                                description: descCtrl.text.trim(),
                                category: catCtrl.text.trim(),
                                price: double.tryParse(priceCtrl.text.trim()) ??
                                    widget.product.price,
                                imageUrl: imgCtrl.text.trim(),
                                quantity: widget.product.quantity,
                                isActive: isActive,
                              ));
                            } catch (e) {
                              setState(() {
                                isSaving = false;
                                errorMessage =
                                    e.toString().replaceAll('Exception: ', '');
                              });
                            }
                          },
                    child: Text(
                        isSaving ? 'Сохранение...' : 'Сохранить изменения',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
