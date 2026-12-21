import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/courier_models.dart';

class CourierOrderCard extends StatelessWidget {
  final CourierOrder order;
  final bool isActionLoading;
  final VoidCallback onCopyAddress;
  final VoidCallback onCallCustomer;
  final VoidCallback onOpenNavigator;
  final VoidCallback onNextStep;

  const CourierOrderCard({
    super.key,
    required this.order,
    required this.isActionLoading,
    required this.onCopyAddress,
    required this.onCallCustomer,
    required this.onOpenNavigator,
    required this.onNextStep,
  });

  @override
  Widget build(BuildContext context) {
    final isReady = order.status == 'ready';
    final isAssigned = order.status == 'courier_assigned';
    final mins = order.createdAt != null
        ? DateTime.now().difference(order.createdAt!).inMinutes
        : null;

    final statusLabel = isReady
        ? 'Заберите пакет у сборщика'
        : isAssigned
            ? 'Пакет назначен на вас'
            : 'В пути к клиенту';

    final actionLabel = isReady
        ? 'Взять заказ'
        : isAssigned
            ? 'Забрал пакет, выезжаю'
            : 'Заказ вручен клиенту';

    final actionColor = isReady
        ? WoltColors.primary
        : isAssigned
            ? const Color(0xFFB76E00)
            : WoltColors.statusReadyText;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: WoltColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WoltColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                order.shortNumber,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isReady
                      ? WoltColors.statusReadyBg
                      : const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isReady
                        ? WoltColors.statusReadyText
                        : const Color(0xFFB76E00),
                  ),
                ),
              ),
              const Spacer(),
              if (mins != null)
                Text(
                  '$mins мин',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: mins >= 15 ? Colors.red : WoltColors.textSecondary,
                  ),
                ),
            ],
          ),
          if (order.createdAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'Оформлен: ${_formatDateTime(order.createdAt!)}',
              style: const TextStyle(
                fontSize: 12,
                color: WoltColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 14),
          InkWell(
            onTap: onCopyAddress,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WoltColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: WoltColors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.address,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Нажмите, чтобы скопировать адрес',
                          style: TextStyle(
                            fontSize: 12,
                            color: WoltColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.copy,
                    size: 18,
                    color: WoltColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (order.deliveryComment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFB76E00).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: Color(0xFFB76E00),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.deliveryComment,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: WoltColors.textMain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: WoltColors.primary),
                    foregroundColor: WoltColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onCallCustomer,
                  icon: const Icon(Icons.phone_outlined, size: 18),
                  label: Text(
                    order.customerName.isNotEmpty
                        ? 'Позвонить (${order.customerName})'
                        : 'Позвонить клиенту',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: WoltColors.primary),
                    foregroundColor: WoltColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onOpenNavigator,
                  icon: const Icon(Icons.navigation_outlined, size: 18),
                  label: const Text('Навигатор'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Состав пакета (${order.items.fold(0, (s, i) => s + i.quantity)} поз. • ${order.totalAmount.toStringAsFixed(0)} ₽):',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: WoltColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: order.items.map((item) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: WoltColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${item.name} × ${item.quantity}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: WoltColors.primary,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: actionColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: isActionLoading ? null : onNextStep,
              child: Text(
                isActionLoading ? 'Обработка...' : actionLabel,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.${dt.year} в $h:$min';
  }
}
