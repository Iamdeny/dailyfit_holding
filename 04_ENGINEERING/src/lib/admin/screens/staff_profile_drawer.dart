import 'package:flutter/material.dart';
import '../../core/theme/wolt_colors.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'order_details_drawer.dart';

class StaffProfileDrawer extends StatefulWidget {
  final AdminApi api;
  final AdminUserModel user;
  final String storeName;
  final VoidCallback onClose;
  final VoidCallback onEdit;

  const StaffProfileDrawer({
    super.key,
    required this.api,
    required this.user,
    required this.storeName,
    required this.onClose,
    required this.onEdit,
  });

  @override
  State<StaffProfileDrawer> createState() => StaffProfileDrawerState();
}

class StaffProfileDrawerState extends State<StaffProfileDrawer> {
  Map<String, dynamic>? stats;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadStats();
  }

  @override
  void didUpdateWidget(covariant StaffProfileDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id) {
      loadStats();
    }
  }

  Future<void> loadStats() async {
    setState(() => isLoading = true);
    try {
      final data = await widget.api.fetchStaffStats(widget.user.id);
      if (!mounted) return;
      setState(() {
        stats = data;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  String formatPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 &&
        (digits.startsWith('7') || digits.startsWith('8'))) {
      final p = digits.substring(1);
      return '+7 (${p.substring(0, 3)}) ${p.substring(3, 6)}-${p.substring(6, 8)}-${p.substring(8, 10)}';
    }
    return raw.isEmpty ? '—' : '+$digits';
  }

  String roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Администратор';
      case 'picker':
        return 'Сборщик';
      case 'courier':
        return 'Курьер';
      default:
        return 'Клиент';
    }
  }

  String statusRu(String status) {
    switch (status) {
      case 'confirmed':
        return 'Новый';
      case 'assembling':
        return 'Собирается';
      case 'ready':
        return 'Готов к выдаче';
      case 'courier_assigned':
        return 'У курьера';
      case 'delivering':
        return 'В пути';
      case 'delivered':
        return 'Доставлен';
      case 'cancelled':
        return 'Отменён';
      default:
        return status;
    }
  }

  String formatDateTime(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$d.$mo $h:$m';
  }

  void openOrderDetailsModal(Map<String, dynamic> o) {
    final rawId = o['id']?.toString() ?? '';
    final shortNum =
        rawId.length >= 6 ? 'DF-${rawId.substring(0, 6).toUpperCase()}' : rawId;
    final status = o['status']?.toString() ?? '';
    final isCancelled = status == 'cancelled';
    final isDone = status == 'delivered' || status == 'ready';

    final orderModel = AdminOrderModel(
      id: rawId,
      shortNumber: shortNum,
      userId: '',
      darkStoreId: widget.user.homeDarkStoreId ?? '',
      status: status,
      address: o['address']?.toString() ?? '',
      totalAmount: (o['total_amount'] as num?)?.toDouble() ?? 0.0,
      createdAt: DateTime.tryParse(o['created_at']?.toString() ?? ''),
      items: const [],
    );

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: WoltColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 440,
          height: 620,
          child: OrderDetailsDrawer(
            api: widget.api,
            order: orderModel,
            storeName: widget.storeName,
            clientInfo: '',
            eventFilter: widget.user.role == 'picker'
                ? const {
                    'order.created',
                    'order.confirmed',
                    'order.picker_assigned',
                    'order.assembling',
                    'order.ready',
                    'order.cancelled',
                  }
                : widget.user.role == 'courier'
                    ? const {
                        'order.ready',
                        'order.courier_assigned',
                        'order.delivering',
                        'order.delivered',
                        'order.cancelled',
                      }
                    : null,
            pickerInfo: widget.user.role == 'picker' ? widget.user.name : null,
            courierInfo:
                widget.user.role == 'courier' ? widget.user.name : null,
            statusText: statusRu(status),
            statusBg: isCancelled
                ? WoltColors.statusOffBg
                : isDone
                    ? WoltColors.statusReadyBg
                    : WoltColors.primaryLight,
            statusFg: isCancelled
                ? WoltColors.statusOffText
                : isDone
                    ? WoltColors.statusReadyText
                    : WoltColors.primary,
            onClose: () => Navigator.pop(ctx),
            onOpenStatus: () => Navigator.pop(ctx),
            onOpenReassign: () => Navigator.pop(ctx),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final isCourier = u.role == 'courier';
    final isPicker = u.role == 'picker';
    final isStaff = isCourier || isPicker || u.role == 'admin';

    final pickedToday = (stats?['picked_today'] as num?)?.toInt() ?? 0;
    final pickedTotal = (stats?['picked_total'] as num?)?.toInt() ?? 0;
    final deliveredToday = (stats?['delivered_today'] as num?)?.toInt() ?? 0;
    final deliveredTotal = (stats?['delivered_total'] as num?)?.toInt() ?? 0;
    final deliveredSum = (stats?['delivered_sum'] as num?)?.toDouble() ?? 0.0;
    final recentOrders = (stats?['recent_orders'] as List?) ?? [];

    return Material(
      color: WoltColors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                const Text(
                  'Карточка профиля',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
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
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: WoltColors.background,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: WoltColors.primaryLight,
                            child: Text(
                              (u.name.isNotEmpty ? u.name[0] : 'С')
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: WoltColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.name.isEmpty ? 'Без имени' : u.name,
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  formatPhone(u.phone),
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: WoltColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: WoltColors.primaryLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              roleLabel(u.role),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: WoltColors.primary,
                              ),
                            ),
                          ),
                          if (isStaff)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: u.isActive
                                    ? WoltColors.statusReadyBg
                                    : const Color(0xFFFFF4E5),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                u.isActive
                                    ? 'Доступ активен'
                                    : 'Ожидает активации',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: u.isActive
                                      ? WoltColors.statusReadyText
                                      : const Color(0xFFB76E00),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (u.homeDarkStoreId != null &&
                          u.homeDarkStoreId!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Склад: ${widget.storeName}',
                          style: const TextStyle(
                              fontSize: 13, color: WoltColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (isCourier || isPicker) ...[
                  const Text(
                    'Показатели работы',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            border: Border.all(color: WoltColors.border),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isCourier
                                    ? 'Доставлено (24ч)'
                                    : 'Собрано (24ч)',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: WoltColors.textSecondary),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${isCourier ? deliveredToday : pickedToday} зак.',
                                style: const TextStyle(
                                    fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            border: Border.all(color: WoltColors.border),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isCourier ? 'Всего доставок' : 'Всего сборок',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: WoltColors.textSecondary),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${isCourier ? deliveredTotal : pickedTotal} зак.',
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: WoltColors.primary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isCourier) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        border: Border.all(color: WoltColors.border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Общая сумма доставок:',
                              style: TextStyle(fontSize: 13)),
                          Text(
                            '${deliveredSum.toStringAsFixed(0)} ₽',
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: WoltColors.statusReadyText),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  const Text(
                    'Последние заказы сотрудника',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (recentOrders.isEmpty)
                    const Text('Выполненных заказов пока нет',
                        style: TextStyle(color: WoltColors.textSecondary))
                  else
                    ...recentOrders.map((o) {
                      final rawId = o['id']?.toString() ?? '';
                      final shortNum = rawId.length >= 6
                          ? 'DF-${rawId.substring(0, 6).toUpperCase()}'
                          : rawId;
                      final amount =
                          (o['total_amount'] as num?)?.toDouble() ?? 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => openOrderDetailsModal(
                              Map<String, dynamic>.from(o as Map)),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(color: WoltColors.border),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(shortNum,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13)),
                                    const SizedBox(width: 8),
                                    Text(
                                      statusRu(o['status']?.toString() ?? ''),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: WoltColors.primary,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    const Spacer(),
                                    Text('${amount.toStringAsFixed(0)} ₽',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13)),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.chevron_right,
                                        size: 16,
                                        color: WoltColors.textSecondary),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  o['address']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: WoltColors.textSecondary),
                                ),
                                Text(
                                  formatDateTime(
                                      o['created_at']?.toString() ?? ''),
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: WoltColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: WoltColors.border)),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: WoltColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: widget.onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Настроить роль и склад',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
