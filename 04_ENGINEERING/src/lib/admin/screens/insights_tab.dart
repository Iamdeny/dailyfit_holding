import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import '../../core/widgets/wolt_toast.dart';

class InsightsTab extends StatefulWidget {
  final AdminApi api;
  final List<DarkStoreModel> stores;

  const InsightsTab({super.key, required this.api, required this.stores});

  @override
  State<InsightsTab> createState() => InsightsTabState();
}

class InsightsTabState extends State<InsightsTab> {
  InsightsModel? data;
  String storeFilter = '';
  int daysFilter = 1; // По умолчанию показываем сводку за Сегодня (24ч)
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadInsights();
  }

  Future<void> loadInsights() async {
    setState(() => isLoading = true);
    try {
      final res = await widget.api.fetchInsights(
        darkStoreId: storeFilter,
        days: daysFilter,
      );
      if (!mounted) return;
      setState(() {
        data = res;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      showWoltToast(
        context,
        e.toString().replaceAll('Exception: ', ''),
        icon: Icons.error_outline,
        iconColor: WoltColors.statusOffText,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxTopQty = (data != null && data!.topProducts.isNotEmpty)
        ? data!.topProducts
            .map((e) => e.quantity)
            .reduce((a, b) => a > b ? a : b)
        : 1;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            const Text('Аналитика и сводка',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: storeFilter,
                  isExpanded: true,
                  focusColor: Colors.transparent,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: WoltColors.primary),
                  items: [
                    const DropdownMenuItem(
                        value: '', child: Text('Все дарксторы')),
                    ...widget.stores.map((s) => DropdownMenuItem(
                        value: s.id,
                        child: Text(s.name, overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => storeFilter = v);
                      loadInsights();
                    }
                  },
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: WoltColors.primary),
            tooltip: 'Обновить аналитику',
            onPressed: loadInsights,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: WoltColors.surface,
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                buildPeriodChip('Сегодня (24ч)', 1),
                buildPeriodChip('7 дней', 7),
                buildPeriodChip('30 дней', 30),
                buildPeriodChip('За всё время', 0),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: isLoading || data == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          buildKpiCard(
                            title: 'Выручка (доставлено)',
                            value:
                                '${data!.deliveredRevenue.toStringAsFixed(0)} ₽',
                            subtitle:
                                'В работе: +${data!.activeRevenue.toStringAsFixed(0)} ₽ (${data!.activeCount} зак.)',
                            icon: Icons.payments_outlined,
                            accent: WoltColors.statusReadyText,
                          ),
                          buildKpiCard(
                            title: 'Выполнено заказов',
                            value: '${data!.deliveredCount}',
                            subtitle: 'Активных сейчас: ${data!.activeCount}',
                            icon: Icons.check_circle_outline,
                            accent: WoltColors.primary,
                          ),
                          buildKpiCard(
                            title: 'Средний чек',
                            value: '${data!.averageCheck.toStringAsFixed(0)} ₽',
                            subtitle: 'По доставленным заказам',
                            icon: Icons.shopping_cart_checkout,
                            accent: WoltColors.primary,
                          ),
                          buildKpiCard(
                            title: 'Отмены заказов',
                            value:
                                '${data!.cancelledCount} (${data!.cancelRatePct.toStringAsFixed(1)}%)',
                            subtitle:
                                'Сумма отмен: ${data!.cancelledAmount.toStringAsFixed(0)} ₽',
                            icon: Icons.cancel_outlined,
                            accent: WoltColors.statusOffText,
                          ),
                          buildKpiCard(
                            title: 'Исключения при сборке',
                            value: '${data!.excludedItemsCount} шт.',
                            subtitle:
                                'Упущено: ${data!.excludedItemsAmount.toStringAsFixed(0)} ₽',
                            icon: Icons.remove_shopping_cart_outlined,
                            accent: const Color(0xFFB76E00),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: WoltColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: WoltColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Топ-5 продаваемых товаров',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 14),
                            if (data!.topProducts.isEmpty)
                              const Text(
                                'За выбранный период продаж еще не было',
                                style:
                                    TextStyle(color: WoltColors.textSecondary),
                              )
                            else
                              ...List.generate(data!.topProducts.length, (idx) {
                                final item = data!.topProducts[idx];
                                final ratio = maxTopQty > 0
                                    ? (item.quantity / maxTopQty)
                                        .clamp(0.05, 1.0)
                                    : 0.0;
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 28,
                                            height: 28,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: WoltColors.primaryLight,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '${idx + 1}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: WoltColors.primary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              item.name,
                                              style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          Text(
                                            '${item.quantity} шт',
                                            style: const TextStyle(
                                                color: WoltColors.textSecondary,
                                                fontWeight: FontWeight.w600),
                                          ),
                                          const SizedBox(width: 20),
                                          SizedBox(
                                            width: 90,
                                            child: Text(
                                              '${item.revenue.toStringAsFixed(0)} ₽',
                                              textAlign: TextAlign.right,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: ratio,
                                          minHeight: 6,
                                          backgroundColor:
                                              WoltColors.background,
                                          valueColor:
                                              const AlwaysStoppedAnimation(
                                                  WoltColors.primary),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget buildPeriodChip(String label, int days) {
    final selected = daysFilter == days;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: WoltColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : WoltColors.textMain,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) {
        setState(() => daysFilter = days);
        loadInsights();
      },
    );
  }

  Widget buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: WoltColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WoltColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 13,
                      color: WoltColors.textSecondary,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(value,
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(subtitle,
              style: const TextStyle(
                  fontSize: 12, color: WoltColors.textSecondary)),
        ],
      ),
    );
  }
}
