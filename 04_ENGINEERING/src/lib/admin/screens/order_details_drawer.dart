import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';

class OrderDetailsDrawer extends StatefulWidget {
  final AdminApi api;
  final AdminOrderModel order;
  final String storeName;
  final String clientInfo;
  final String? pickerInfo;
  final String? courierInfo;
  final String statusText;
  final Color statusBg;
  final Color statusFg;
  final VoidCallback onClose;
  final VoidCallback onOpenStatus;
  final VoidCallback onOpenReassign;
  final VoidCallback? onCancel;
  final Set<String>? eventFilter;

  const OrderDetailsDrawer({
    super.key,
    required this.api,
    required this.order,
    required this.storeName,
    required this.clientInfo,
    this.pickerInfo,
    this.courierInfo,
    required this.statusText,
    required this.statusBg,
    required this.statusFg,
    required this.onClose,
    required this.onOpenStatus,
    required this.onOpenReassign,
    this.onCancel,
    this.eventFilter,
  });

  @override
  State<OrderDetailsDrawer> createState() => OrderDetailsDrawerState();
}

class OrderDetailsDrawerState extends State<OrderDetailsDrawer> {
  OrderDetailsModel? details;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadDetails();
  }

  @override
  void didUpdateWidget(covariant OrderDetailsDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.id != widget.order.id ||
        oldWidget.order.status != widget.order.status) {
      loadDetails();
    }
  }

  Future<void> loadDetails() async {
    setState(() => isLoading = true);
    try {
      final res = await widget.api.fetchOrderDetails(widget.order.id);
      if (!mounted) return;
      setState(() {
        details = res;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  String eventLabel(String type) {
    switch (type) {
      case 'order.created':
        return 'Заказ создан клиентом';
      case 'order.confirmed':
        return 'Подтвержден и передан на склад';
      case 'order.picker_assigned':
        return 'Назначен сборщик';
      case 'order.assembling':
        return 'Сборка началась';
      case 'order.ready':
        return 'Заказ собран и готов к выдаче';
      case 'order.courier_assigned':
        return 'Назначен курьер';
      case 'order.staff_reassigned':
        return 'Исполнители изменены администратором';
      case 'order.delivering':
        return 'Курьер выехал к клиенту';
      case 'order.delivered':
        return 'Заказ вручен клиенту';
      case 'order.cancelled':
        return 'Заказ отменен';
      default:
        return type;
    }
  }

  String formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$d.$mo $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final isClosed = o.status == 'delivered' || o.status == 'cancelled';

    return Material(
      color: WoltColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Text(
                  'Заказ ${o.shortNumber}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.statusBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.statusText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: widget.statusFg,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                    icon: const Icon(Icons.close), onPressed: widget.onClose),
              ],
            ),
          ),
          const Divider(height: 1, color: WoltColors.border),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: WoltColors.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Даркстор: ${widget.storeName}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14)),
                            if (widget.clientInfo.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('Клиент: ${widget.clientInfo}',
                                  style: const TextStyle(fontSize: 13)),
                            ],
                            const SizedBox(height: 4),
                            Text('Адрес: ${o.address}',
                                style: const TextStyle(fontSize: 13)),
                            if (widget.pickerInfo != null) ...[
                              const SizedBox(height: 4),
                              Text('Сборщик: ${widget.pickerInfo}',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: WoltColors.textSecondary)),
                            ],
                            if (widget.courierInfo != null) ...[
                              const SizedBox(height: 4),
                              Text('Курьер: ${widget.courierInfo}',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: WoltColors.textSecondary)),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text('Состав заказа (чек)',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      if (details == null || details!.items.isEmpty)
                        const Text('Позиции не найдены',
                            style: TextStyle(color: WoltColors.textSecondary))
                      else
                        ...details!.items.map((item) => Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                border: Border.all(color: WoltColors.border),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: WoltColors.background,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: item.imageUrl.isNotEmpty
                                        ? Image.network(item.imageUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                                    Icons.fastfood_outlined,
                                                    size: 18))
                                        : const Icon(Icons.fastfood_outlined,
                                            size: 18),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(item.productName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13)),
                                        Text(
                                          '${item.unitPrice.toStringAsFixed(0)} ₽ × ${item.quantity} шт${item.externalId.isNotEmpty ? " • 1С: ${item.externalId}" : ""}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: WoltColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${item.totalPrice.toStringAsFixed(0)} ₽',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14),
                                  ),
                                ],
                              ),
                            )),
                      const Divider(height: 24, color: WoltColors.border),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Итого по заказу:',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                          Text('${o.totalAmount.toStringAsFixed(0)} ₽',
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: WoltColors.primary)),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Text('История заказа (Timeline)',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      if (details == null || details!.timeline.isEmpty)
                        const Text('Событий пока нет',
                            style: TextStyle(color: WoltColors.textSecondary))
                      else
                        ...() {
                          final filteredEvents = widget.eventFilter == null
                              ? details!.timeline
                              : details!.timeline
                                  .where((e) =>
                                      widget.eventFilter!.contains(e.eventType))
                                  .toList();

                          final uniqueEvents = <OrderTimelineItem>[];
                          for (final ev in filteredEvents) {
                            if (uniqueEvents.isEmpty ||
                                uniqueEvents.last.eventType != ev.eventType) {
                              uniqueEvents.add(ev);
                            }
                          }

                          return uniqueEvents.map((ev) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  children: [
                                    const Icon(Icons.circle,
                                        size: 8, color: WoltColors.primary),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(eventLabel(ev.eventType),
                                          style: const TextStyle(fontSize: 13)),
                                    ),
                                    Text(
                                      formatTime(ev.createdAt),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: WoltColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ));
                        }(),
                    ],
                  ),
          ),
          if (!isClosed)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: WoltColors.border)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onOpenStatus,
                          icon: const Icon(Icons.sync_alt, size: 16),
                          label: const Text('Статус'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onOpenReassign,
                          icon: const Icon(Icons.person_pin_outlined, size: 16),
                          label: const Text('Исполнители'),
                        ),
                      ),
                    ],
                  ),
                  if (widget.onCancel != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: WoltColors.statusOffText,
                          side:
                              const BorderSide(color: WoltColors.statusOffText),
                        ),
                        onPressed: widget.onCancel,
                        icon: const Icon(Icons.cancel_outlined, size: 16),
                        label: const Text('Отменить заказ'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
