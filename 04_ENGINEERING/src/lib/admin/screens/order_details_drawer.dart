import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import '../../core/widgets/wolt_toast.dart';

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
  final VoidCallback? onOrderUpdated;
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
    this.onOrderUpdated,
    this.eventFilter,
  });

  @override
  State<OrderDetailsDrawer> createState() => OrderDetailsDrawerState();
}

class OrderDetailsDrawerState extends State<OrderDetailsDrawer> {
  OrderDetailsModel? details;
  bool isLoading = true;
  bool isExcluding = false;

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

  Future<void> _openExcludeItemDialog(dynamic item) async {
    final reasonCtrl = TextEditingController(text: 'Нет в наличии на складе');
    bool markOutOfStock = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: WoltColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            'Исключить «${item.productName}»?',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Позиция будет отменена в чеке, а сумма заказа пересчитается автоматически.',
                  style: TextStyle(
                    fontSize: 13,
                    color: WoltColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    'Нет в наличии на складе',
                    'Повреждена упаковка',
                    'Истёк срок годности',
                    'По просьбе клиента',
                  ].map((preset) {
                    return ActionChip(
                      label: Text(preset, style: const TextStyle(fontSize: 12)),
                      onPressed: () {
                        setDialogState(() {
                          reasonCtrl.text = preset;
                          markOutOfStock =
                              preset == 'Нет в наличии на складе' ||
                                  preset == 'Истёк срок годности';
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(
                    labelText: 'Причина исключения',
                    filled: true,
                    fillColor: WoltColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: WoltColors.primary,
                  title: const Text(
                    'Снять товар с витрины',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Обнулить остаток товара в каталоге',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: markOutOfStock,
                  onChanged: (v) => setDialogState(() => markOutOfStock = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: WoltColors.statusOffText,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Исключить позицию'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    setState(() => isExcluding = true);
    try {
      await widget.api.cancelOrderItem(
        orderId: widget.order.id,
        itemId: item.id,
        reason: reasonCtrl.text.trim().isEmpty
            ? 'Исключено администратором'
            : reasonCtrl.text.trim(),
        markOutOfStock: markOutOfStock,
      );
      await loadDetails();
      widget.onOrderUpdated?.call();
      if (mounted) {
        showWoltToast(
          context,
          'Позиция «${item.productName}» исключена',
          icon: Icons.check_circle_outline,
          iconColor: WoltColors.statusReadyText,
        );
      }
    } catch (e) {
      if (mounted) {
        showWoltToast(
          context,
          e.toString().replaceAll('Exception: ', ''),
          icon: Icons.error_outline,
          iconColor: WoltColors.statusOffText,
        );
      }
    } finally {
      if (mounted) setState(() => isExcluding = false);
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
      case 'order.item_cancelled':
        return 'Позиция исключена из заказа';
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

    double activeTotal = o.totalAmount;
    if (details != null && details!.items.isNotEmpty) {
      activeTotal = details!.items
          .where((it) => it.status != 'cancelled')
          .fold<double>(0.0, (sum, it) => sum + it.totalPrice);
    }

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
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: widget.statusBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      widget.statusText,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: widget.statusFg,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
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
                        ...details!.items.map((item) {
                          final isCancelled = item.status == 'cancelled';
                          final reason = item.cancelReason ?? '';
                          return Opacity(
                            opacity: isCancelled ? 0.65 : 1.0,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isCancelled
                                    ? const Color(0xFFFFF5F5)
                                    : WoltColors.surface,
                                border: Border.all(
                                  color: isCancelled
                                      ? WoltColors.statusOffText
                                          .withValues(alpha: 0.4)
                                      : WoltColors.border,
                                ),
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
                                        Text(
                                          item.productName,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                            decoration: isCancelled
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                        ),
                                        Text(
                                          '${item.unitPrice.toStringAsFixed(0)} ₽ × ${item.quantity} шт${item.externalId.isNotEmpty ? " • 1С: ${item.externalId}" : ""}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: WoltColors.textSecondary),
                                        ),
                                        if (isCancelled) ...[
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: WoltColors.statusOffBg,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'Исключён${reason.isNotEmpty ? " • $reason" : ""}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: WoltColors.statusOffText,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${item.totalPrice.toStringAsFixed(0)} ₽',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      decoration: isCancelled
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: isCancelled
                                          ? WoltColors.textSecondary
                                          : WoltColors.textMain,
                                    ),
                                  ),
                                  if (!isClosed &&
                                      !isCancelled &&
                                      item.id.isNotEmpty &&
                                      details!.items
                                              .where((i) =>
                                                  i.status != 'cancelled')
                                              .length >
                                          1) ...[
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip: 'Исключить позицию',
                                      onPressed: isExcluding
                                          ? null
                                          : () => _openExcludeItemDialog(item),
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                        size: 20,
                                        color: WoltColors.statusOffText,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                      const Divider(height: 24, color: WoltColors.border),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Итого по заказу:',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                          Text('${activeTotal.toStringAsFixed(0)} ₽',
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
                          final uniqueEvents = [];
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
