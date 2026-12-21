import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../dark_store/domain/models/saved_address.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../../orders/presentation/pages/order_tracking_page.dart';

class SmartHeader extends StatelessWidget {
  const SmartHeader({super.key});

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Доброе утро';
    if (hour < 18) return 'Добрый день';
    return 'Добрый вечер';
  }

  IconData _iconForLabel(String label) {
    if (label == 'Дом') return Icons.home_outlined;
    if (label == 'Работа') return Icons.work_outline;
    return Icons.location_on_outlined;
  }

  void _openAddAddressForm(BuildContext parentContext) {
    final addrCtrl = TextEditingController();
    final commentCtrl = TextEditingController();
    String selectedLabel = 'Дом';

    final presets = [
      'г. Мирный, ул. Тихонова, 7',
      'г. Мирный, Ленинградский пр-т, 15',
      'г. Мирный, ул. Советская, 12',
      'г. Мирный, ул. Ойунского, 4',
    ];

    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: WoltColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: WoltColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const Text(
                'Новый адрес доставки',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Row(
                children: ['Дом', 'Работа', 'Другое'].map((lbl) {
                  final active = selectedLabel == lbl;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        _iconForLabel(lbl),
                        size: 16,
                        color: active ? Colors.white : WoltColors.textMain,
                      ),
                      label: Text(lbl),
                      selected: active,
                      selectedColor: WoltColors.primary,
                      backgroundColor: WoltColors.background,
                      labelStyle: TextStyle(
                        color: active ? Colors.white : WoltColors.textMain,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) =>
                          setSheetState(() => selectedLabel = lbl),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addrCtrl,
                decoration: InputDecoration(
                  labelText: 'Улица, дом, квартира',
                  hintText: 'Например: г. Мирный, ул. Тихонова, 7',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  filled: true,
                  fillColor: WoltColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: presets
                    .map(
                      (p) => ActionChip(
                        backgroundColor: WoltColors.background,
                        label: Text(
                          p.replaceFirst('г. Мирный, ', ''),
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () => addrCtrl.text = p,
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentCtrl,
                decoration: InputDecoration(
                  labelText: 'Подъезд, этаж, домофон',
                  hintText: 'Например: 2 подъезд, 4 этаж, код 42К',
                  prefixIcon: const Icon(Icons.door_front_door_outlined),
                  filled: true,
                  fillColor: WoltColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: WoltColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    final text = addrCtrl.text.trim();
                    if (text.isEmpty) return;
                    final item = SavedAddress(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      label: selectedLabel,
                      address: text,
                      comment: commentCtrl.text.trim(),
                    );
                    parentContext
                        .read<DarkStoreBloc>()
                        .add(AddSavedAddressRequested(item));
                    Navigator.pop(ctx);
                  },
                  child: const Text(
                    'Сохранить адрес',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAddressesSheet(BuildContext context) {
    final bloc = context.read<DarkStoreBloc>();
    showModalBottomSheet(
      context: context,
      backgroundColor: WoltColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => BlocBuilder<DarkStoreBloc, DarkStoreState>(
        bloc: bloc,
        builder: (_, state) {
          final addresses = state is DarkStoreLoaded
              ? state.savedAddresses
              : const <SavedAddress>[];
          final activeId =
              state is DarkStoreLoaded ? state.activeAddress?.id : null;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: WoltColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const Text(
                  'Куда доставить?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                if (addresses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Добавьте домашний или рабочий адрес, чтобы оформлять заказы в 1 клик',
                      style: TextStyle(
                          fontSize: 13, color: WoltColors.textSecondary),
                    ),
                  )
                else
                  ...addresses.map((addr) {
                    final isSelected = addr.id == activeId;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? WoltColors.primaryLight
                            : WoltColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? WoltColors.primary
                              : WoltColors.border,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          _iconForLabel(addr.label),
                          color: WoltColors.primary,
                        ),
                        title: Text(
                          '${addr.label} • ${addr.address}',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        subtitle: addr.comment.isNotEmpty
                            ? Text(
                                addr.comment,
                                style: const TextStyle(fontSize: 12),
                              )
                            : null,
                        trailing: isSelected
                            ? const Icon(Icons.check_circle,
                                color: WoltColors.primary)
                            : IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: WoltColors.textSecondary),
                                onPressed: () => bloc
                                    .add(DeleteSavedAddressRequested(addr.id)),
                              ),
                        onTap: () {
                          bloc.add(SelectSavedAddressRequested(addr.id));
                          Navigator.pop(ctx);
                        },
                      ),
                    );
                  }),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: WoltColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openAddAddressForm(context);
                    },
                    icon: const Icon(Icons.add),
                    label: const Text(
                      'Добавить новый адрес',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getGreeting(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: WoltColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  BlocBuilder<DarkStoreBloc, DarkStoreState>(
                    builder: (context, state) {
                      String addressText = 'Определение адреса...';
                      if (state is DarkStoreLoaded) {
                        if (state.activeAddress != null) {
                          addressText =
                              '${state.activeAddress!.label} • ${state.activeAddress!.address}';
                        } else {
                          addressText =
                              '${state.darkStore.name} • Выберите адрес';
                        }
                      } else if (state is DarkStoreError) {
                        addressText = 'Укажите адрес доставки';
                      }
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _openAddressesSheet(context),
                        child: Row(
                          children: [
                            const Icon(Icons.location_on,
                                size: 17, color: WoltColors.primary),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                addressText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.textMain,
                                ),
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down,
                                size: 18, color: WoltColors.textSecondary),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OrderTrackingPage()),
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: WoltColors.primaryLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.bolt, size: 16, color: WoltColors.primary),
                    SizedBox(width: 4),
                    Text(
                      '~15 мин',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: WoltColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
