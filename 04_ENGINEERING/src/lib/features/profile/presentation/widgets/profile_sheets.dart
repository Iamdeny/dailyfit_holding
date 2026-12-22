import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../catalog/presentation/pages/address_map_picker_page.dart';
import '../../../dark_store/domain/models/saved_address.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../../orders/presentation/pages/order_tracking_page.dart';

IconData _iconForAddressLabel(String label) {
  if (label == 'Дом') return Icons.home_outlined;
  if (label == 'Работа') return Icons.work_outline;
  return Icons.location_on_outlined;
}

void showProfileAddressesSheet(BuildContext context) {
  final bloc = context.read<DarkStoreBloc>();
  showModalBottomSheet(
    context: context,
    backgroundColor: WoltColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => BlocBuilder<DarkStoreBloc, DarkStoreState>(
      bloc: bloc,
      builder: (_, dsState) {
        final addresses = dsState is DarkStoreLoaded
            ? dsState.savedAddresses
            : (dsState is DarkStoreError
                ? dsState.savedAddresses
                : const <SavedAddress>[]);
        final activeId = dsState is DarkStoreLoaded
            ? dsState.activeAddress?.id
            : (dsState is DarkStoreError ? dsState.activeAddress?.id : null);

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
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
                'Адреса доставки',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              if (addresses.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Добавьте домашний или рабочий адрес для быстрой доставки',
                    style: TextStyle(
                      fontSize: 13,
                      color: WoltColors.textSecondary,
                    ),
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
                        color:
                            isSelected ? WoltColors.primary : WoltColors.border,
                      ),
                    ),
                    child: ListTile(
                      leading: Icon(
                        _iconForAddressLabel(addr.label),
                        color: WoltColors.primary,
                      ),
                      title: Text(
                        '${addr.label} • ${addr.address}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: WoltColors.primary,
                            )
                          : IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: WoltColors.textSecondary,
                              ),
                              onPressed: () => bloc.add(
                                DeleteSavedAddressRequested(addr.id),
                              ),
                            ),
                      onTap: () {
                        HapticFeedback.selectionClick();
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
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BlocProvider.value(
                          value: bloc,
                          child: const AddressMapPickerPage(),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add),
                  label: const Text(
                    'Добавить новый адрес',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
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

void showProfileOrdersSheet({
  required BuildContext context,
  required List<Map<String, dynamic>> orders,
  required String Function(String) statusHeadline,
  required String Function(String) formatDateTime,
  required Future<void> Function(Map<String, dynamic>) onRepeatOrder,
  required VoidCallback onReloadOrders,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: WoltColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
              'История заказов',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: orders.isEmpty
                  ? const Center(
                      child: Text(
                        'У вас пока нет оформленных заказов',
                        style: TextStyle(color: WoltColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      itemCount: orders.length,
                      separatorBuilder: (c, i) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final o = orders[idx];
                        final id = o['id']?.toString() ?? '';
                        final status = o['status']?.toString() ?? '';
                        final total =
                            (o['total_amount'] as num?)?.toDouble() ?? 0.0;
                        final createdAt = formatDateTime(
                          o['created_at']?.toString() ?? '',
                        );
                        final address = o['delivery_address']?.toString() ?? '';

                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => OrderTrackingPage(orderId: id),
                              ),
                            ).then((_) => onReloadOrders());
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: WoltColors.background,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: WoltColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      statusHeadline(status),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      '${total.toInt()} ₽',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: WoltColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  address,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      createdAt,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: WoltColors.textSecondary,
                                      ),
                                    ),
                                    if (status == 'delivered' ||
                                        status == 'cancelled')
                                      InkWell(
                                        onTap: () {
                                          Navigator.pop(ctx);
                                          onRepeatOrder(o);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: WoltColors.primaryLight,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Повторить',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: WoltColors.primary,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

void showProfileInfoSheet(BuildContext context, String title, String body) {
  showModalBottomSheet(
    context: context,
    backgroundColor: WoltColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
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
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: WoltColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: WoltColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Понятно',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
