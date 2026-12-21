import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';

class ProductEditorDrawer extends StatefulWidget {
  final AdminProductModel product;
  final VoidCallback onClose;
  final Future<void> Function(AdminProductModel updated) onSave;

  const ProductEditorDrawer({
    super.key,
    required this.product,
    required this.onClose,
    required this.onSave,
  });

  @override
  State<ProductEditorDrawer> createState() => _ProductEditorDrawerState();
}

class _ProductEditorDrawerState extends State<ProductEditorDrawer> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _catCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _imgCtrl;
  late final TextEditingController _extCtrl;
  late final TextEditingController _barcodeCtrl;
  late bool _isActive;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.product.name);
    _catCtrl = TextEditingController(text: widget.product.category);
    _priceCtrl =
        TextEditingController(text: widget.product.price.toStringAsFixed(0));
    _qtyCtrl = TextEditingController(text: widget.product.quantity.toString());
    _descCtrl = TextEditingController(text: widget.product.description);
    _imgCtrl = TextEditingController(text: widget.product.imageUrl);
    _extCtrl = TextEditingController(text: widget.product.externalId);
    _barcodeCtrl = TextEditingController(text: widget.product.barcode);
    _isActive = widget.product.isActive;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _catCtrl.dispose();
    _priceCtrl.dispose();
    _qtyCtrl.dispose();
    _descCtrl.dispose();
    _imgCtrl.dispose();
    _extCtrl.dispose();
    _barcodeCtrl.dispose();
    super.dispose();
  }

  InputDecoration _inputDec(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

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
                const Text(
                  'Редактирование товара',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextField(
                    controller: _nameCtrl, decoration: _inputDec('Название')),
                const SizedBox(height: 12),
                TextField(
                    controller: _catCtrl, decoration: _inputDec('Категория')),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _priceCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: _inputDec('Цена (₽)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _qtyCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: _inputDec('Остаток (шт)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: _inputDec('Описание / вес'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _imgCtrl,
                  decoration: _inputDec('Ссылка на фото (URL)'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _extCtrl,
                        decoration: _inputDec('Артикул 1С'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _barcodeCtrl,
                        decoration: _inputDec('Штрихкод'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Показывать на витрине'),
                  activeThumbColor: WoltColors.primary,
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: WoltColors.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: WoltColors.statusOffBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: WoltColors.statusOffText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isSaving
                        ? null
                        : () async {
                            setState(() {
                              _isSaving = true;
                              _errorMessage = null;
                            });
                            try {
                              await widget.onSave(
                                AdminProductModel(
                                  id: widget.product.id,
                                  externalId: _extCtrl.text.trim(),
                                  barcode: _barcodeCtrl.text.trim(),
                                  name: _nameCtrl.text.trim(),
                                  description: _descCtrl.text.trim(),
                                  category: _catCtrl.text.trim(),
                                  price:
                                      double.tryParse(_priceCtrl.text.trim()) ??
                                          widget.product.price,
                                  imageUrl: _imgCtrl.text.trim(),
                                  quantity:
                                      int.tryParse(_qtyCtrl.text.trim()) ??
                                          widget.product.quantity,
                                  isActive: _isActive,
                                ),
                              );
                            } catch (e) {
                              setState(() {
                                _isSaving = false;
                                _errorMessage =
                                    e.toString().replaceAll('Exception: ', '');
                              });
                            }
                          },
                    child: Text(
                      _isSaving ? 'Сохранение...' : 'Сохранить изменения',
                      style: const TextStyle(fontWeight: FontWeight.bold),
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
}
