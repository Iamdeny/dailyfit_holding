import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/time_hm_formatter.dart';
import '../../core/widgets/wolt_dialogs.dart';
import '../../core/widgets/wolt_toast.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';

class DarkStoresTab extends StatelessWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;
  final Future<void> Function() onChanged;

  const DarkStoresTab({
    super.key,
    required this.api,
    required this.stores,
    required this.onChanged,
  });

  void openStoreDialog(BuildContext context, {DarkStoreModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addressCtrl =
        TextEditingController(text: existing?.address ?? 'г. Мирный, ');
    final latCtrl =
        TextEditingController(text: (existing?.latitude ?? 62.5477).toString());
    final lonCtrl = TextEditingController(
        text: (existing?.longitude ?? 113.9809).toString());
    final radiusCtrl = TextEditingController(
        text: (existing?.deliveryRadiusM ?? 5000).toString());
    final thresholdCtrl = TextEditingController(
        text: (existing?.freeDeliveryThreshold ?? 1000).toStringAsFixed(0));
    final openCtrl = TextEditingController(text: existing?.openTime ?? '08:00');
    final closeCtrl =
        TextEditingController(text: existing?.closeTime ?? '23:00');
    bool isActive = existing?.isActive ?? true;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
              existing == null ? 'Новый даркстор' : 'Редактировать даркстор',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                        labelText: 'Название точки',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                TextField(
                    controller: addressCtrl,
                    decoration: InputDecoration(
                        labelText: 'Адрес склада',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: latCtrl,
                            decoration: InputDecoration(
                                labelText: 'Широта (Lat)',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: TextField(
                            controller: lonCtrl,
                            decoration: InputDecoration(
                                labelText: 'Долгота (Lon)',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12))))),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: radiusCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: InputDecoration(
                          labelText: 'Радиус доставки (м)',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: thresholdCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration: InputDecoration(
                          labelText: 'Бесплатно от (₽)',
                          hintText: '1000',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: openCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [TimeHmFormatter()],
                        decoration: InputDecoration(
                          labelText: 'Открытие (ЧЧ:ММ)',
                          hintText: '08:00',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: closeCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [TimeHmFormatter()],
                        decoration: InputDecoration(
                          labelText: 'Закрытие (ЧЧ:ММ)',
                          hintText: '23:00',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Прием заказов активен'),
                  activeThumbColor: WoltColors.primary,
                  value: isActive,
                  onChanged: (v) => setDialogState(() => isActive = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(ctx),
                child: const Text('Отмена')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: isSaving
                  ? null
                  : () async {
                      final openNorm = TimeHmFormatter.normalizeAndValidate(
                        openCtrl.text.trim().isEmpty ? '08:00' : openCtrl.text,
                      );
                      final closeNorm = TimeHmFormatter.normalizeAndValidate(
                        closeCtrl.text.trim().isEmpty
                            ? '23:00'
                            : closeCtrl.text,
                      );
                      if (openNorm == null || closeNorm == null) {
                        showWoltToast(
                          context,
                          'Укажите корректное время в формате ЧЧ:ММ (00:00 – 23:59)',
                          icon: Icons.error_outline,
                          iconColor: WoltColors.statusOffText,
                        );
                        return;
                      }

                      setDialogState(() => isSaving = true);
                      try {
                        final lat = double.parse(latCtrl.text.trim());
                        final lon = double.parse(lonCtrl.text.trim());
                        final radius = int.parse(radiusCtrl.text.trim());
                        final threshold =
                            double.tryParse(thresholdCtrl.text.trim()) ??
                                1000.0;

                        if (existing == null) {
                          await api.createDarkStore(
                            name: nameCtrl.text.trim(),
                            address: addressCtrl.text.trim(),
                            latitude: lat,
                            longitude: lon,
                            radiusM: radius,
                            isActive: isActive,
                            openTime: openNorm,
                            closeTime: closeNorm,
                            freeDeliveryThreshold: threshold,
                          );
                        } else {
                          await api.updateDarkStore(DarkStoreModel(
                            id: existing.id,
                            name: nameCtrl.text.trim(),
                            address: addressCtrl.text.trim(),
                            latitude: lat,
                            longitude: lon,
                            deliveryRadiusM: radius,
                            isActive: isActive,
                            openTime: openNorm,
                            closeTime: closeNorm,
                            freeDeliveryThreshold: threshold,
                          ));
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        await onChanged();
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                      }
                    },
              child: Text(isSaving ? 'Сохранение...' : 'Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  void openBusyModeDialog(BuildContext context, DarkStoreModel store) {
    showWoltOptionsDialog(
      context: context,
      headerIcon: Icons.local_fire_department_rounded,
      headerIconColor: const Color(0xFFD92D20),
      title: 'Режим «Час-пик»: ${store.name}',
      subtitle:
          'Используйте при нехватке курьеров или завале на сборке. Время доставки для покупателей увеличится автоматически, а по истечении таймера режим выключится сам.',
      options: [
        WoltDialogOption(
          icon: Icons.local_fire_department_rounded,
          iconColor: const Color(0xFFB76E00),
          title: '+15 минут к доставке (на 1 час)',
          subtitle: 'Небольшая очередь на сборке или 1 свободный курьер',
          onTap: () => _applyBusyMode(context, store, extraMin: 15, hours: 1),
        ),
        WoltDialogOption(
          icon: Icons.local_fire_department_rounded,
          iconColor: const Color(0xFFD92D20),
          title: '+25 минут к доставке (на 2 часа)',
          subtitle: 'Пиковая нагрузка, не хватает курьеров на линии',
          onTap: () => _applyBusyMode(context, store, extraMin: 25, hours: 2),
        ),
        WoltDialogOption(
          icon: Icons.local_fire_department_rounded,
          iconColor: const Color(0xFFD92D20),
          title: '+35 минут к доставке (на 3 часа)',
          subtitle: 'Сильный завал / непогода / разгрузка крупной поставки',
          onTap: () => _applyBusyMode(context, store, extraMin: 35, hours: 3),
        ),
      ],
      footer: store.isBusyNow
          ? OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: WoltColors.statusReadyText,
                side: const BorderSide(color: WoltColors.statusReadyText),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () {
                Navigator.pop(context);
                _applyBusyMode(context, store, extraMin: 0, hours: 0);
              },
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Выключить «Час-пик» (штатный режим)'),
            )
          : null,
    );
  }

  Future<void> _applyBusyMode(
    BuildContext context,
    DarkStoreModel store, {
    required int extraMin,
    required int hours,
  }) async {
    try {
      await api.setDarkStoreBusyMode(
        darkStoreId: store.id,
        extraMinutes: extraMin,
        durationHours: hours,
      );
      await onChanged();
      if (context.mounted) {
        showWoltToast(
          context,
          extraMin > 0
              ? '«Час-пик» включён: +$extraMin мин на $hours ч.'
              : 'Режим «Час-пик» выключен',
          icon: extraMin > 0
              ? Icons.local_fire_department_rounded
              : Icons.check_circle_outline,
          iconColor: extraMin > 0
              ? const Color(0xFFD92D20)
              : WoltColors.statusReadyText,
        );
      }
    } catch (e) {
      if (context.mounted) showWoltErrorToast(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        title: const Text('Управление дарксторами',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white),
              onPressed: () => openStoreDialog(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Добавить даркстор'),
            ),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: stores.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final store = stores[index];
          final isBusy = store.isBusyNow;
          final busyUntilText = isBusy ? store.busyUntil!.toHm() : '';
          return Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: WoltColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isBusy
                      ? const Color(0xFFD92D20).withValues(alpha: 0.5)
                      : WoltColors.border,
                )),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${store.name} (${store.isActive ? "Открыт" : "Закрыт"})',
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (isBusy) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: WoltColors.statusOffBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Час-пик: +${store.busyExtraMinutes} мин до $busyUntilText',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: WoltColors.statusOffText,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                          '${store.address} • Радиус: ${store.deliveryRadiusM} м • Режим: ${store.openTime}–${store.closeTime} • Бесплатно от ${store.freeDeliveryThreshold.toInt()} ₽',
                          style:
                              const TextStyle(color: WoltColors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isBusy
                        ? WoltColors.statusOffText
                        : const Color(0xFFB76E00),
                    side: BorderSide(
                      color: isBusy
                          ? WoltColors.statusOffText
                          : const Color(0xFFB76E00),
                    ),
                  ),
                  onPressed: () => openBusyModeDialog(context, store),
                  icon:
                      const Icon(Icons.local_fire_department_rounded, size: 18),
                  label: Text(isBusy ? 'Час-пик ВКЛ' : 'Час-пик'),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: store.isActive,
                  activeThumbColor: WoltColors.primary,
                  onChanged: (v) async {
                    await api.updateDarkStore(DarkStoreModel(
                      id: store.id,
                      name: store.name,
                      address: store.address,
                      latitude: store.latitude,
                      longitude: store.longitude,
                      deliveryRadiusM: store.deliveryRadiusM,
                      isActive: v,
                      openTime: store.openTime,
                      closeTime: store.closeTime,
                      freeDeliveryThreshold: store.freeDeliveryThreshold,
                    ));
                    await onChanged();
                  },
                ),
                IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => openStoreDialog(context, existing: store)),
              ],
            ),
          );
        },
      ),
    );
  }
}
