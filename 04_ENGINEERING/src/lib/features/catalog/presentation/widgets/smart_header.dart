import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/widgets/wolt_toast.dart';
import '../../../dark_store/domain/models/saved_address.dart';

import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../pages/address_map_picker_page.dart';

class SmartHeader extends StatelessWidget {
  const SmartHeader({super.key});

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 6) return 'Доброй ночи';
    if (hour < 12) return 'Доброе утро';
    if (hour < 18) return 'Добрый день';
    return 'Добрый вечер';
  }

  IconData _iconForLabel(String label) {
    if (label == 'Дом') return Icons.home_outlined;
    if (label == 'Работа') return Icons.work_outline;
    return Icons.location_on_outlined;
  }

  void _openAddressesSheet(BuildContext context) {
    final bloc = context.read<DarkStoreBloc>();

    showModalBottomSheet(
      context: context,
      backgroundColor: WoltColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => BlocBuilder<DarkStoreBloc, DarkStoreState>(
        bloc: bloc,
        builder: (_, state) {
          final addresses = state is DarkStoreLoaded
              ? state.savedAddresses
              : (state is DarkStoreError
                  ? state.savedAddresses
                  : const <SavedAddress>[]);
          final activeId = state is DarkStoreLoaded
              ? state.activeAddress?.id
              : (state is DarkStoreError ? state.activeAddress?.id : null);

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
                  'Куда доставить?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                if (addresses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Добавьте домашний или рабочий адрес, чтобы оформлять заказы в 1 клик',
                      style: TextStyle(
                          fontSize: 13, color: WoltColors.textSecondary),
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
                          color: isSelected
                              ? WoltColors.primary
                              : WoltColors.border,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          _iconForLabel(addr.label),
                          color: WoltColors.primary,
                        ),
                        title: Text(
                          '${addr.label} • ${addr.address}',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        subtitle: addr.comment.isNotEmpty
                            ? Text(
                                addr.comment,
                                style: const TextStyle(fontSize: 12),
                              )
                            : null,
                        trailing: isSelected
                            ? const Icon(Icons.check_circle,
                                color: WoltColors.primary)
                            : IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: WoltColors.textSecondary),
                                onPressed: () => bloc
                                    .add(DeleteSavedAddressRequested(addr.id)),
                              ),
                        onTap: () {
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
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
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

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DarkStoreBloc, DarkStoreState>(
        builder: (context, state) {
      final SavedAddress? activeAddr = state is DarkStoreLoaded
          ? state.activeAddress
          : (state is DarkStoreError ? state.activeAddress : null);
      final bool isOpen = state is DarkStoreLoaded;
      final bool isStoreClosed = state is DarkStoreError &&
          state.message.toLowerCase().contains('закрыт');
      final bool isBusy = state is DarkStoreLoaded && state.darkStore.isBusyNow;
      final int etaMin =
          state is DarkStoreLoaded ? state.darkStore.estimatedDeliveryMin : 15;
      final int extraMin =
          state is DarkStoreLoaded ? state.darkStore.busyExtraMinutes : 0;
      final String closeTime =
          state is DarkStoreLoaded ? state.darkStore.closeTime : '';
      final String storeTitle =
          state is DarkStoreLoaded ? state.darkStore.name : '';
      final String badgeText = !isOpen
          ? (isStoreClosed ? 'Закрыт' : 'Недоступен')
          : isBusy
              ? 'Час-пик • ~$etaMin мин'
              : (closeTime.isNotEmpty
                  ? 'До $closeTime • ~$etaMin мин'
                  : 'Открыт • ~$etaMin мин');

      String addressText = 'Определение адреса...';
      if (activeAddr != null) {
        addressText = '${activeAddr.label} • ${activeAddr.address}';
      } else if (state is DarkStoreLoaded) {
        addressText = '${state.darkStore.name} • Выберите адрес';
      } else if (state is DarkStoreError) {
        addressText = isStoreClosed ? state.message : 'Укажите адрес доставки';
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getGreeting(),
                      style: const TextStyle(
                        fontSize: 13,
                        color: WoltColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _openAddressesSheet(context),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on,
                              size: 17, color: WoltColors.primary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              addressText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: WoltColors.textMain,
                              ),
                            ),
                          ),
                          const Icon(Icons.keyboard_arrow_down,
                              size: 18, color: WoltColors.textSecondary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  HapticFeedback.lightImpact();
                  context
                      .read<DarkStoreBloc>()
                      .add(const ResolveDarkStoreRequested());
                  showWoltToast(
                    context,
                    !isOpen
                        ? 'Проверяем доступность дарксторов...'
                        : isBusy
                            ? '«$storeTitle»: повышенный спрос (+$extraMin мин) • доставка ~$etaMin мин'
                            : 'Даркстор «$storeTitle» открыт • доставка ~$etaMin мин',
                    icon: !isOpen
                        ? Icons.sync_rounded
                        : isBusy
                            ? Icons.local_fire_department_rounded
                            : Icons.storefront_rounded,
                    iconColor: !isOpen
                        ? WoltColors.primary
                        : isBusy
                            ? const Color(0xFFD92D20)
                            : WoltColors.statusReadyText,
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: !isOpen || isBusy
                        ? const Color(0xFFFFF4E5)
                        : const Color(0xFFE6F7ED),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      if (isBusy)
                        const Icon(
                          Icons.local_fire_department_rounded,
                          size: 14,
                          color: Color(0xFFD92D20),
                        )
                      else
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isOpen
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFB76E00),
                            shape: BoxShape.circle,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: !isOpen
                              ? const Color(0xFFB76E00)
                              : isBusy
                                  ? const Color(0xFFD92D20)
                                  : const Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (isBusy) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFB76E00).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_fire_department_rounded,
                    size: 18,
                    color: Color(0xFFD92D20),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Повышенный спрос: время доставки увеличено на +$extraMin мин (~$etaMin мин)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF9A3412),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      );
    });
  }
}
