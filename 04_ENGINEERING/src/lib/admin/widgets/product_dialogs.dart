import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';
import '../services/admin_api.dart';
import '../../core/widgets/wolt_toast.dart';

class ProductDialogs {
  static InputDecoration _inputDec(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  static void showNewProductDialog({
    required BuildContext context,
    required AdminApi api,
    required String? storeId,
    required Future<void> Function() onSuccess,
  }) {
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
        title: const Text(
          'Новая позиция в меню',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: extCtrl,
                decoration: _inputDec('Артикул 1С (необязательно)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: _inputDec('Название товара'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: catCtrl,
                decoration: _inputDec('Категория'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: _inputDec('Цена (₽)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: _inputDec('Остаток (шт)'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: WoltColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (storeId == null || nameCtrl.text.trim().isEmpty) return;
              await api.bulkSync(storeId, [
                {
                  'external_id': extCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'category': catCtrl.text.trim(),
                  'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                  'quantity': int.tryParse(qtyCtrl.text.trim()) ?? 0,
                }
              ]);
              if (ctx.mounted) Navigator.pop(ctx);
              await onSuccess();
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }

  static void showBulkCsvDialog({
    required BuildContext context,
    required AdminApi api,
    required String? storeId,
    required Future<void> Function() onSuccess,
  }) {
    final csvCtrl = TextEditingController(
      text:
          '1C-201;Сыр Голландский 200г;Сыры;280;15\n1C-202;Яблоки Гала 1кг;Фрукты;190;30',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Массовый импорт (CSV / 1С)',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Формат: Артикул_1С;Название;Категория;Цена;Остаток',
                style: TextStyle(fontSize: 13, color: WoltColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: csvCtrl,
                maxLines: 8,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: WoltColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (storeId == null) return;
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
                final count = await api.bulkSync(storeId, items);
                if (ctx.mounted) Navigator.pop(ctx);
                await onSuccess();
                if (context.mounted) {
                  showWoltToast(
                    context,
                    'Синхронизировано товаров: $count',
                    icon: Icons.check_circle_outline,
                    iconColor: WoltColors.statusReadyText,
                  );
                }
              }
            },
            child: const Text('Загрузить'),
          ),
        ],
      ),
    );
  }
}
