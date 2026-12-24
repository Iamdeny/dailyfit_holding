import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/picker_models.dart';

class SlaTimerBadge extends StatefulWidget {
  final DateTime createdAt;
  final bool isStopped;

  const SlaTimerBadge({
    super.key,
    required this.createdAt,
    this.isStopped = false,
  });

  @override
  State<SlaTimerBadge> createState() => _SlaTimerBadgeState();
}

class _SlaTimerBadgeState extends State<SlaTimerBadge> {
  Timer? _ticker;
  late Duration _elapsed;

  @override
  void initState() {
    super.initState();
    _elapsed = DateTime.now().difference(widget.createdAt);
    if (!widget.isStopped) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {
            _elapsed = DateTime.now().difference(widget.createdAt);
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safeSecs = _elapsed.isNegative ? 0 : _elapsed.inSeconds;
    final mins = safeSecs ~/ 60;
    final secs = safeSecs % 60;
    final formatted =
        '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

    Color bg = WoltColors.statusReadyBg;
    Color fg = WoltColors.statusReadyText;
    if (widget.isStopped) {
      bg = WoltColors.background;
      fg = WoltColors.textSecondary;
    } else if (mins >= 5) {
      bg = const Color(0xFFFFEBEB);
      fg = const Color(0xFFD92D20);
    } else if (mins >= 3) {
      bg = const Color(0xFFFFF4E5);
      fg = const Color(0xFFB76E00);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            widget.isStopped ? 'Собран' : '$formatted / 05:00',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  final PickerOrder order;
  final bool isSelected;
  final VoidCallback onTap;

  const OrderCard({
    super.key,
    required this.order,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final totalUnits = order.items.fold<int>(0, (sum, i) => sum + i.quantity);
    final positionsCount = order.items.length;
    final isReady = order.status == 'ready';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: WoltColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? WoltColors.primary : WoltColors.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: WoltColors.primaryLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                        size: 18,
                        color: WoltColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      order.shortNumber,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                SlaTimerBadge(
                  createdAt: order.createdAt,
                  isStopped: isReady,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      size: 16,
                      color: WoltColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$positionsCount поз. • $totalUnits ед.',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: WoltColors.textMain,
                      ),
                    ),
                  ],
                ),
                Text(
                  _statusLabel(order.status),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: WoltColors.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'assembling':
        return 'В сборке';
      case 'ready':
        return 'На полке выдачи';
      default:
        return 'Новый заказ';
    }
  }
}

class OrderDetailPane extends StatelessWidget {
  final PickerOrder order;
  final bool isBusy;
  final Function(OrderItemModel) onToggleItem;
  final VoidCallback onAdvanceStatus;
  final Future<void> Function(
    OrderItemModel item,
    String reason,
    bool markOutOfStock,
  )? onExcludeItem;

  const OrderDetailPane({
    super.key,
    required this.order,
    required this.isBusy,
    required this.onToggleItem,
    required this.onAdvanceStatus,
    this.onExcludeItem,
  });

  void _openExcludeSheet(BuildContext context, OrderItemModel item) {
    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        'Исключить «${item.name}»?',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.close,
                          color: WoltColors.textSecondary),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Позиция будет убрана из заказа, а сумма для покупателя пересчитается автоматически.',
                  style: TextStyle(
                    fontSize: 13,
                    color: WoltColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                _reasonOption(
                  ctx: ctx,
                  icon: Icons.inventory_2_outlined,
                  title: 'Нет на полке (закончился)',
                  subtitle: 'Исключить из заказа и снять товар с витрины',
                  color: const Color(0xFFD92D20),
                  onTap: () {
                    Navigator.pop(ctx);
                    onExcludeItem?.call(item, 'Нет на полке', true);
                  },
                ),
                const SizedBox(height: 8),
                _reasonOption(
                  ctx: ctx,
                  icon: Icons.broken_image_outlined,
                  title: 'Повреждена упаковка / брак',
                  subtitle: 'Исключить только из этого заказа',
                  color: const Color(0xFFB76E00),
                  onTap: () {
                    Navigator.pop(ctx);
                    onExcludeItem?.call(item, 'Повреждена упаковка', false);
                  },
                ),
                const SizedBox(height: 8),
                _reasonOption(
                  ctx: ctx,
                  icon: Icons.event_busy_outlined,
                  title: 'Истёк срок годности',
                  subtitle: 'Исключить и снять партию с витрины',
                  color: const Color(0xFFD92D20),
                  onTap: () {
                    Navigator.pop(ctx);
                    onExcludeItem?.call(item, 'Истёк срок годности', true);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _reasonOption({
    required BuildContext ctx,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: WoltColors.background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: WoltColors.textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: WoltColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: WoltColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeItems = order.items.where((i) => !i.isCancelled).toList();
    final bool allPicked =
        activeItems.isNotEmpty && activeItems.every((item) => item.isPicked);
    final bool isPicking = order.status == 'assembling';
    final bool isIncoming =
        order.status == 'confirmed' || order.status == 'created';
    final totalUnits = activeItems.fold<int>(0, (sum, i) => sum + i.quantity);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: WoltColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: WoltColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'МАРКИРОВКА ПАКЕТА',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: WoltColors.textSecondary,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order.shortNumber,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: WoltColors.primary,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            SlaTimerBadge(
                              createdAt: order.createdAt,
                              isStopped: order.status == 'ready',
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Всего: $totalUnits шт.',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: WoltColors.textMain,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: WoltColors.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.edit_note,
                            size: 18,
                            color: WoltColors.primary,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Подпишите номер заказа на пакете и поставьте на стеллаж выдачи курьерам',
                              style: TextStyle(
                                fontSize: 12,
                                color: WoltColors.textMain,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Чек-лист сборки',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  if (isPicking)
                    Text(
                      'Собрано: ${activeItems.where((i) => i.isPicked).length} из ${activeItems.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: WoltColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (order.items.isEmpty)
                const Text(
                  'Список позиций пуст',
                  style: TextStyle(color: WoltColors.textSecondary),
                ),
              ...order.items.map(
                (item) => _buildChecklistRow(context, item, isPicking),
              ),
            ],
          ),
        ),
        if (order.status != 'ready')
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: WoltColors.surface,
              border: Border(top: BorderSide(color: WoltColors.border)),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isIncoming
                      ? WoltColors.primary
                      : (allPicked
                          ? WoltColors.statusReadyText
                          : WoltColors.textSecondary),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: isBusy || (isPicking && !allPicked)
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        onAdvanceStatus();
                      },
                child: isBusy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        isIncoming
                            ? 'Взять заказ в сборку'
                            : (allPicked
                                ? 'Сборка завершена • На полку выдачи'
                                : 'Отметьте все позиции галочкой'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildChecklistRow(
    BuildContext context,
    OrderItemModel item,
    bool isPicking,
  ) {
    final shortBarcode = item.barcode.length >= 4
        ? item.barcode.substring(item.barcode.length - 4)
        : item.barcode;
    final cancelled = item.isCancelled;
    return GestureDetector(
      onTap: (isPicking && !cancelled)
          ? () {
              HapticFeedback.selectionClick();
              onToggleItem(item);
            }
          : null,
      child: Opacity(
        opacity: cancelled ? 0.6 : 1.0,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cancelled
                ? const Color(0xFFFFF5F5)
                : (item.isPicked ? WoltColors.background : WoltColors.surface),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: cancelled
                  ? WoltColors.statusOffText.withValues(alpha: 0.4)
                  : (item.isPicked
                      ? WoltColors.statusReadyText
                      : WoltColors.border),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: WoltColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: item.imageUrl.isNotEmpty
                    ? Image.network(
                        item.imageUrl,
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
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: (item.isPicked || cancelled)
                            ? WoltColors.textSecondary
                            : WoltColors.textMain,
                        decoration: (item.isPicked || cancelled)
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (cancelled)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: WoltColors.statusOffBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Исключён${item.cancelReason.isNotEmpty ? " • ${item.cancelReason}" : ""}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: WoltColors.statusOffText,
                              ),
                            ),
                          )
                        else if (item.category.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: WoltColors.primaryLight,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.category,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: WoltColors.primary,
                              ),
                            ),
                          ),
                        if (!cancelled && shortBarcode.isNotEmpty)
                          Text(
                            'ШК: •••$shortBarcode',
                            style: const TextStyle(
                              fontSize: 11,
                              color: WoltColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!cancelled) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: item.isPicked
                        ? WoltColors.statusReadyBg
                        : WoltColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${item.quantity}x',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: item.isPicked
                          ? WoltColors.statusReadyText
                          : WoltColors.primary,
                    ),
                  ),
                ),
                if (isPicking &&
                    onExcludeItem != null &&
                    item.id.isNotEmpty &&
                    order.items.where((i) => !i.isCancelled).length > 1) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Нет на полке / исключить',
                    icon: const Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFD92D20),
                      size: 22,
                    ),
                    onPressed: () => _openExcludeSheet(context, item),
                  ),
                ],
                if (isPicking)
                  Checkbox(
                    value: item.isPicked,
                    activeColor: WoltColors.statusReadyText,
                    onChanged: (val) => onToggleItem(item),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
