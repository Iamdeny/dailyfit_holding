import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/wolt_colors.dart';

class CourierProfileScreen extends StatelessWidget {
  final String courierName;
  final String courierPhone;
  final int deliveredTodayCount;
  final double deliveredTodaySum;
  final List<Map<String, dynamic>> completedOrders;
  final Future<Map<String, dynamic>> Function(String orderId) onFetchDetails;
  final VoidCallback onLogout;

  const CourierProfileScreen({
    super.key,
    required this.courierName,
    required this.courierPhone,
    required this.deliveredTodayCount,
    required this.deliveredTodaySum,
    required this.completedOrders,
    required this.onFetchDetails,
    required this.onLogout,
  });

  String formatPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 &&
        (digits.startsWith('7') || digits.startsWith('8'))) {
      final p = digits.substring(1);
      return '+7 (${p.substring(0, 3)}) ${p.substring(3, 6)}-${p.substring(6, 8)}-${p.substring(8, 10)}';
    }
    return raw.isEmpty ? 'Телефон не указан' : '+$digits';
  }

  String get initials {
    final parts = courierName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'КП';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Завершить смену?',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'Вы выйдете с линии и перестанете получать звуковые уведомления о новых заказах на складе.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Остаться на линии'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: WoltColors.statusOffText,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Выйти со смены'),
          ),
        ],
      ),
    );
    if (ok == true) {
      onLogout();
    }
  }

  String eventLabel(String type) {
    switch (type) {
      case 'order.created':
        return 'Заказ оформлен клиентом';
      case 'order.confirmed':
        return 'Подтверждён и передан на сборку';
      case 'order.picker_assigned':
        return 'Сборщик принял заказ';
      case 'order.assembling':
        return 'Сборка на складе';
      case 'order.ready':
        return 'Собран и выложен на полку';
      case 'order.courier_assigned':
        return 'Вы взяли заказ';
      case 'order.delivering':
        return 'Выехали к клиенту';
      case 'order.delivered':
        return 'Вручен клиенту';
      case 'order.cancelled':
        return 'Отменён';
      default:
        return type;
    }
  }

  String formatClock(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$d.$mo.$y • $h:$m';
  }

  void openOrderSheet(BuildContext context, Map<String, dynamic> order) {
    final orderId = order['id']?.toString() ?? '';
    final shortNumber = order['shortNumber']?.toString() ?? '';
    final address = order['address']?.toString() ?? '';
    final comment = order['comment']?.toString() ?? '';
    final amount = (order['amount'] as num?)?.toDouble() ?? 0.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: WoltColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.45,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => FutureBuilder<Map<String, dynamic>>(
          future: onFetchDetails(orderId),
          builder: (context, snap) {
            final timeline = (snap.data?['timeline'] as List?) ?? [];
            final items = (snap.data?['items'] as List?) ?? [];

            DateTime? takenAt;
            DateTime? deliveredAt;
            for (final ev in timeline) {
              final type = ev['event_type']?.toString() ?? '';
              final dt = DateTime.tryParse(ev['created_at']?.toString() ?? '')
                  ?.toLocal();
              if (type == 'order.courier_assigned' && dt != null) {
                takenAt = dt;
              }
              if (type == 'order.delivered' && dt != null) {
                deliveredAt = dt;
              }
            }
            final deliveryMins = (takenAt != null && deliveredAt != null)
                ? deliveredAt.difference(takenAt).inMinutes
                : null;

            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
                Row(
                  children: [
                    Text(
                      shortNumber,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.copy,
                          size: 18, color: WoltColors.primary),
                      tooltip: 'Скопировать номер заказа',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: shortNumber));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Номер $shortNumber скопирован'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: WoltColors.statusReadyBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Вручен',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: WoltColors.statusReadyText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: WoltColors.background,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        address,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      if (comment.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          comment,
                          style: const TextStyle(
                              fontSize: 13, color: WoltColors.textSecondary),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'Сумма чека: ${amount.toStringAsFixed(0)} ₽',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: WoltColors.primary),
                          ),
                          if (deliveryMins != null) ...[
                            const Spacer(),
                            Text(
                              'В пути: ${deliveryMins < 1 ? "< 1" : deliveryMins} мин',
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: WoltColors.statusReadyText),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Хронология доставки',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                if (snap.connectionState == ConnectionState.waiting)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (snap.hasError)
                  Text(
                    'Не удалось загрузить события: ${snap.error}',
                    style: const TextStyle(color: WoltColors.statusOffText),
                  )
                else if (timeline.isEmpty)
                  const Text('События по заказу не найдены',
                      style: TextStyle(color: WoltColors.textSecondary))
                else
                  ...() {
                    final uniqueTimeline = <dynamic>[];
                    for (final ev in timeline) {
                      final type = ev['event_type']?.toString() ?? '';
                      if (uniqueTimeline.isEmpty ||
                          (uniqueTimeline.last['event_type']?.toString() ??
                                  '') !=
                              type) {
                        uniqueTimeline.add(ev);
                      }
                    }
                    return uniqueTimeline.map((ev) {
                      final type = ev['event_type']?.toString() ?? '';
                      final dt =
                          DateTime.tryParse(ev['created_at']?.toString() ?? '')
                              ?.toLocal();
                      final isCourierStep = type == 'order.courier_assigned' ||
                          type == 'order.delivering' ||
                          type == 'order.delivered';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Icon(
                              isCourierStep
                                  ? Icons.check_circle
                                  : Icons.radio_button_checked,
                              size: 16,
                              color: isCourierStep
                                  ? WoltColors.statusReadyText
                                  : WoltColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                eventLabel(type),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isCourierStep
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                            if (dt != null)
                              Text(
                                formatClock(dt),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: WoltColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      );
                    });
                  }(),
                if (items.isNotEmpty) ...[
                  const Divider(height: 24, color: WoltColors.border),
                  const Text(
                    'Состав пакета',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...items.map((it) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${it['product_name']} × ${it['quantity']}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            Text(
                              '${((it['total_price'] as num?)?.toDouble() ?? 0).toStringAsFixed(0)} ₽',
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      )),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Профиль курьера',
          style: TextStyle(
              color: WoltColors.textMain,
              fontSize: 18,
              fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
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
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: WoltColors.primaryLight,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: WoltColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        courierName.isEmpty ? 'Курьер DailyFood' : courierName,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatPhone(courierPhone),
                        style: const TextStyle(
                            fontSize: 14, color: WoltColors.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: WoltColors.statusReadyBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.circle,
                                size: 8, color: WoltColors.statusReadyText),
                            SizedBox(width: 6),
                            Text(
                              'На линии • Смена открыта',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: WoltColors.statusReadyText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: WoltColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: WoltColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Доставлено за 24ч',
                        style: TextStyle(
                            fontSize: 13, color: WoltColors.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$deliveredTodayCount зак.',
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: WoltColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: WoltColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Сумма заказов',
                        style: TextStyle(
                            fontSize: 13, color: WoltColors.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${deliveredTodaySum.toStringAsFixed(0)} ₽',
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: WoltColors.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: WoltColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: WoltColors.border),
            ),
            child: ListTile(
              leading: const Icon(Icons.notifications_active_outlined,
                  color: WoltColors.primary),
              title: const Text('Проверить звук и вибрацию',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Тест сигнала поступления нового заказа',
                  style: TextStyle(fontSize: 12)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                const MethodChannel('dailyfood/alerts')
                    .invokeMethod('newOrderAlert');
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Тестовый сигнал отправлен'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Выполненные доставки (нажмите для деталей)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (completedOrders.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: WoltColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: WoltColors.border),
              ),
              child: const Center(
                child: Text(
                  'За текущую смену ещё нет вручённых заказов',
                  style: TextStyle(color: WoltColors.textSecondary),
                ),
              ),
            )
          else
            ...completedOrders.map((o) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => openOrderSheet(context, o),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: WoltColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: WoltColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle,
                              color: WoltColors.statusReadyText, size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${o['shortNumber']} • ${o['address']}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14),
                                ),
                                if ((o['time'] as String).isNotEmpty)
                                  Text(
                                    'Оформлен в ${o['time']} • Нажмите для хронологии',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: WoltColors.textSecondary),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            '${(o['amount'] as double).toStringAsFixed(0)} ₽',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right,
                              size: 18, color: WoltColors.textSecondary),
                        ],
                      ),
                    ),
                  ),
                )),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: WoltColors.statusOffText,
                side: const BorderSide(color: WoltColors.statusOffText),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => confirmLogout(context),
              icon: const Icon(Icons.logout),
              label: const Text(
                'Завершить смену и выйти',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
