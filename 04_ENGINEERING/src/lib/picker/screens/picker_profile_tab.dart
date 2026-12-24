import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/picker_models.dart';
import '../../core/widgets/wolt_toast.dart';

class PickerProfileTab extends StatelessWidget {
  final String staffPhone;
  final List<PickerOrder> orders;
  final VoidCallback onLogout;

  const PickerProfileTab({
    super.key,
    required this.staffPhone,
    required this.orders,
    required this.onLogout,
  });

  String _formatPhone(String digits) {
    if (digits.length == 11 && digits.startsWith('7')) {
      return '+7 (${digits.substring(1, 4)}) ${digits.substring(4, 7)}-${digits.substring(7, 9)}-${digits.substring(9, 11)}';
    }
    return digits;
  }

  @override
  Widget build(BuildContext context) {
    final readyCount = orders.where((o) => o.status == 'ready').length;
    final inWorkCount = orders.where((o) => o.status == 'assembling').length;
    final newCount = orders
        .where((o) => o.status == 'confirmed' || o.status == 'created')
        .length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: WoltColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: WoltColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: WoltColors.primaryLight,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  color: WoltColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Сборщик на смене',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatPhone(staffPhone),
                      style: const TextStyle(
                        fontSize: 14,
                        color: WoltColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: WoltColors.statusReadyBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Активен',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: WoltColors.statusReadyText,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _statCard('Новые', newCount, const Color(0xFFB76E00)),
            const SizedBox(width: 10),
            _statCard('В работе', inWorkCount, WoltColors.primary),
            const SizedBox(width: 10),
            _statCard('Собрано', readyCount, WoltColors.statusReadyText),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: WoltColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: WoltColors.border),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.notifications_active_outlined,
                  color: WoltColors.primary,
                ),
                title: const Text(
                  'Проверить сигнал нового заказа',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Звуковой сигнал и виброотклик терминала'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  HapticFeedback.heavyImpact();
                  const MethodChannel('dailyfood/alerts')
                      .invokeMethod('newOrderAlert');
                  showWoltToast(
                    context,
                    'Тестовый сигнал отправлен на терминал',
                    icon: Icons.notifications_active_outlined,
                    iconColor: WoltColors.primary,
                  );
                },
              ),
              const Divider(height: 1, color: WoltColors.border),
              ListTile(
                leading: const Icon(
                  Icons.logout,
                  color: WoltColors.statusOffText,
                ),
                title: const Text(
                  'Завершить смену и выйти',
                  style: TextStyle(
                    color: WoltColors.statusOffText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: onLogout,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statCard(String title, int value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: WoltColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WoltColors.border),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                color: WoltColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
