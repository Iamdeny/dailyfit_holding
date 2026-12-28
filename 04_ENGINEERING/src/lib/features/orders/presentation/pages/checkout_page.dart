import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/widgets/wolt_toast.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../../catalog/presentation/pages/address_map_picker_page.dart';
import '../../../dark_store/domain/models/saved_address.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';
import '../../../dark_store/presentation/bloc/dark_store_state.dart';
import '../../data/models/order_model.dart';
import '../bloc/order_bloc.dart';
import '../bloc/order_event.dart';
import '../bloc/order_state.dart';
import 'order_tracking_page.dart';
import 'package:url_launcher/url_launcher.dart';

class CheckoutPage extends StatefulWidget {
  final String initialPickerNote;
  const CheckoutPage({super.key, this.initialPickerNote = ''});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _streetController = TextEditingController();
  final _aptController = TextEditingController();
  final _entranceController = TextEditingController();
  final _floorController = TextEditingController();
  final _intercomController = TextEditingController();
  final _noteController = TextEditingController();

  bool _leaveAtDoor = false;
  int _courierTip = 0;
  bool _isResolvingLocation = false;
  double? _savedLat;
  double? _savedLon;
  String? _selectedAddressId;

  @override
  void initState() {
    super.initState();
    _applyAddressFromState(context.read<DarkStoreBloc>().state);
  }

  void _applyAddressFromState(DarkStoreState dsState) {
    SavedAddress? active;
    if (dsState is DarkStoreLoaded) {
      active = dsState.activeAddress ??
          (dsState.savedAddresses.isNotEmpty
              ? dsState.savedAddresses.first
              : null);
    } else if (dsState is DarkStoreError) {
      active = dsState.activeAddress ??
          (dsState.savedAddresses.isNotEmpty
              ? dsState.savedAddresses.first
              : null);
    }

    if (active != null) {
      _selectedAddressId = active.id;
      _streetController.text =
          active.streetHouse.isNotEmpty ? active.streetHouse : active.address;
      _aptController.text = active.apartment;
      _entranceController.text = active.entrance;
      _floorController.text = active.floor;
      _intercomController.text = active.intercom;
      _noteController.text = active.courierNote;
      _savedLat = active.latitude;
      _savedLon = active.longitude;
    }
  }

  @override
  void dispose() {
    _streetController.dispose();
    _aptController.dispose();
    _entranceController.dispose();
    _floorController.dispose();
    _intercomController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _composeAddress() {
    final street = _streetController.text.trim();
    final apt = _aptController.text.trim();
    if (apt.isEmpty) return street;
    return '$street, кв. $apt';
  }

  String _composeComment() {
    final parts = <String>[];
    if (widget.initialPickerNote.trim().isNotEmpty) {
      parts.add('[Сборка: ${widget.initialPickerNote.trim()}]');
    }
    if (_leaveAtDoor) {
      parts.add('[Оставить у двери]');
    }
    if (_entranceController.text.trim().isNotEmpty) {
      parts.add('${_entranceController.text.trim()} подъезд');
    }
    if (_floorController.text.trim().isNotEmpty) {
      parts.add('${_floorController.text.trim()} этаж');
    }
    if (_intercomController.text.trim().isNotEmpty) {
      parts.add('домофон ${_intercomController.text.trim()}');
    }
    if (_noteController.text.trim().isNotEmpty) {
      parts.add(_noteController.text.trim());
    }
    if (_courierTip > 0) {
      parts.add('[Чаевые курьеру: $_courierTip ₽]');
    }
    return parts.join(', ');
  }

  InputDecoration _cellDecoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: WoltColors.background,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  Future<void> _submitOrder(
    BuildContext context,
    CartState cartState,
  ) async {
    if (_streetController.text.trim().isEmpty) {
      showWoltToast(
        context,
        'Укажите улицу и номер дома',
        icon: Icons.location_off_outlined,
        iconColor: const Color(0xFFB76E00),
      );
      return;
    }

    setState(() {
      _isResolvingLocation = true;
    });

    final orderBloc = context.read<OrderBloc>();

    double lat = _savedLat ?? 62.5477;
    double lon = _savedLon ?? 113.9809;

    if (_savedLat == null || _savedLon == null) {
      try {
        final position = await getIt<LocationService>()
            .getCurrentPosition()
            .timeout(const Duration(seconds: 4));
        lat = position.latitude;
        lon = position.longitude;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _isResolvingLocation = false;
    });

    orderBloc.add(
      CreateOrderRequested(
        items: cartState.items,
        totalAmount: cartState.totalAmount + _courierTip,
        address: _composeAddress(),
        deliveryComment: _composeComment(),
        paymentMethod: PaymentMethod.card,
        latitude: lat,
        longitude: lon,
      ),
    );
  }

  IconData _iconForLabel(String label) {
    if (label == 'Дом') return Icons.home_outlined;
    if (label == 'Работа') return Icons.work_outline;
    return Icons.location_on_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<OrderBloc>(),
      child: BlocListener<DarkStoreBloc, DarkStoreState>(
        listener: (context, dsState) {
          _applyAddressFromState(dsState);
          setState(() {});
        },
        child: Scaffold(
          backgroundColor: WoltColors.background,
          appBar: AppBar(
            backgroundColor: WoltColors.surface,
            surfaceTintColor: Colors.transparent,
            title: const Text(
              'Оформление заказа',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          body: BlocConsumer<OrderBloc, OrderState>(
            listener: (context, state) {
              if (state is OrderSuccess) {
                context.read<CartBloc>().add(ClearCart());

                if (state.order.paymentStatus == 'pending' &&
                    state.order.paymentUrl.isNotEmpty) {
                  final uri = Uri.tryParse(state.order.paymentUrl);
                  if (uri != null) {
                    launchUrl(
                      uri,
                      mode: LaunchMode.platformDefault,
                      webOnlyWindowName: '_blank',
                    );
                  }
                }

                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderTrackingPage(orderId: state.order.id),
                  ),
                  (route) => route.isFirst,
                );
              }

              if (state is OrderStockConflict) {
                Navigator.pop(context, state.conflicts);
              }

              if (state is OrderFailure) {
                showWoltErrorToast(context, state.message);
              }
            },
            builder: (context, state) {
              if (state is OrderLoading || _isResolvingLocation) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              return BlocBuilder<CartBloc, CartState>(
                builder: (context, cartState) {
                  final grandTotal =
                      (cartState.totalAmount + _courierTip).toInt();

                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Карточка экспресс-доставки Wolt
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: WoltColors.border),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: WoltColors.primaryLight,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.bolt_rounded,
                                        color: WoltColors.primary,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Экспресс-доставка курьером',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'Привезём за ~15–20 мин прямо до двери',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: WoltColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              // Карточка адреса с выбором сохранённых адресов + «Оставить у двери»
                              Material(
                                color: WoltColors.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  side: const BorderSide(
                                      color: WoltColors.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'Адрес доставки',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  WoltColors.primary,
                                              padding: EdgeInsets.zero,
                                            ),
                                            onPressed: () {
                                              final dsBloc =
                                                  context.read<DarkStoreBloc>();
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      BlocProvider.value(
                                                    value: dsBloc,
                                                    child:
                                                        const AddressMapPickerPage(),
                                                  ),
                                                ),
                                              );
                                            },
                                            icon:
                                                const Icon(Icons.add, size: 18),
                                            label: const Text(
                                              'Новый адрес',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      // Горизонтальный выбор сохранённых адресов (Дом / Работа и др.)
                                      BlocBuilder<DarkStoreBloc,
                                          DarkStoreState>(
                                        builder: (context, dsState) {
                                          final addresses =
                                              dsState is DarkStoreLoaded
                                                  ? dsState.savedAddresses
                                                  : (dsState is DarkStoreError
                                                      ? dsState.savedAddresses
                                                      : const <SavedAddress>[]);
                                          final activeId = dsState
                                                  is DarkStoreLoaded
                                              ? dsState.activeAddress?.id
                                              : (dsState is DarkStoreError
                                                  ? dsState.activeAddress?.id
                                                  : null);

                                          if (addresses.isEmpty) {
                                            return const SizedBox(height: 8);
                                          }

                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              top: 6,
                                              bottom: 12,
                                            ),
                                            child: SizedBox(
                                              height: 40,
                                              child: ListView.separated(
                                                scrollDirection:
                                                    Axis.horizontal,
                                                itemCount: addresses.length,
                                                separatorBuilder: (_, __) =>
                                                    const SizedBox(width: 8),
                                                itemBuilder: (ctx, idx) {
                                                  final addr = addresses[idx];
                                                  final isSelected = addr.id ==
                                                      (_selectedAddressId ??
                                                          activeId);
                                                  return InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    onTap: () {
                                                      HapticFeedback
                                                          .selectionClick();
                                                      setState(() {
                                                        _selectedAddressId =
                                                            addr.id;
                                                        _streetController
                                                            .text = addr
                                                                .streetHouse
                                                                .isNotEmpty
                                                            ? addr.streetHouse
                                                            : addr.address;
                                                        _aptController.text =
                                                            addr.apartment;
                                                        _entranceController
                                                                .text =
                                                            addr.entrance;
                                                        _floorController.text =
                                                            addr.floor;
                                                        _intercomController
                                                                .text =
                                                            addr.intercom;
                                                        _noteController.text =
                                                            addr.courierNote;
                                                        _savedLat =
                                                            addr.latitude;
                                                        _savedLon =
                                                            addr.longitude;
                                                      });
                                                      context
                                                          .read<DarkStoreBloc>()
                                                          .add(
                                                            SelectSavedAddressRequested(
                                                              addr.id,
                                                            ),
                                                          );
                                                    },
                                                    child: AnimatedContainer(
                                                      duration: const Duration(
                                                        milliseconds: 150,
                                                      ),
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 12,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isSelected
                                                            ? WoltColors.primary
                                                            : WoltColors
                                                                .background,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(12),
                                                        border: Border.all(
                                                          color: isSelected
                                                              ? WoltColors
                                                                  .primary
                                                              : WoltColors
                                                                  .border,
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            _iconForLabel(
                                                                addr.label),
                                                            size: 16,
                                                            color: isSelected
                                                                ? Colors.white
                                                                : WoltColors
                                                                    .primary,
                                                          ),
                                                          const SizedBox(
                                                              width: 6),
                                                          Text(
                                                            '${addr.label} • ${addr.streetHouse.isNotEmpty ? addr.streetHouse : addr.address}',
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: isSelected
                                                                  ? Colors.white
                                                                  : WoltColors
                                                                      .textMain,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      TextField(
                                        controller: _streetController,
                                        decoration: InputDecoration(
                                          labelText: 'Улица и номер дома',
                                          hintText:
                                              'Например: г. Мирный, ул. Тихонова, 7',
                                          prefixIcon: const Icon(
                                              Icons.location_on_outlined),
                                          filled: true,
                                          fillColor: WoltColors.background,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: _aptController,
                                              keyboardType:
                                                  TextInputType.number,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly
                                              ],
                                              decoration:
                                                  _cellDecoration('Кв./офис'),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: _entranceController,
                                              keyboardType:
                                                  TextInputType.number,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly
                                              ],
                                              decoration:
                                                  _cellDecoration('Подъезд'),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: _floorController,
                                              keyboardType:
                                                  TextInputType.number,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly
                                              ],
                                              decoration:
                                                  _cellDecoration('Этаж'),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextField(
                                              controller: _intercomController,
                                              decoration:
                                                  _cellDecoration('Домофон'),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      TextField(
                                        controller: _noteController,
                                        decoration: InputDecoration(
                                          labelText: 'Комментарий курьеру',
                                          hintText: 'Код домофона или ориентир',
                                          prefixIcon: const Icon(
                                            Icons.chat_bubble_outline,
                                            size: 18,
                                          ),
                                          filled: true,
                                          fillColor: WoltColors.background,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                      const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 8),
                                        child: Divider(
                                          height: 1,
                                          color: WoltColors.border,
                                        ),
                                      ),
                                      SwitchListTile(
                                        contentPadding: EdgeInsets.zero,
                                        activeThumbColor: WoltColors.primary,
                                        secondary: const Icon(
                                          Icons.door_front_door_outlined,
                                          color: WoltColors.primary,
                                        ),
                                        title: const Text(
                                          'Оставить у двери',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Курьер оставит пакет у двери и позвонит',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                        value: _leaveAtDoor,
                                        onChanged: (v) {
                                          HapticFeedback.selectionClick();
                                          setState(() => _leaveAtDoor = v);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

// Чаевые курьеру Wolt
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: WoltColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons.favorite_border_rounded,
                                          size: 18,
                                          color: WoltColors.primary,
                                        ),
                                        SizedBox(width: 8),
                                        Text(
                                          'Чаевые курьеру',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      '100% суммы получит курьер за быструю доставку',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: WoltColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [0, 50, 100, 150].map((tip) {
                                        final isSelected = _courierTip == tip;
                                        return Expanded(
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              right: tip == 150 ? 0 : 8,
                                            ),
                                            child: InkWell(
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                setState(
                                                    () => _courierTip = tip);
                                              },
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                    milliseconds: 150),
                                                height: 40,
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(
                                                  color: isSelected
                                                      ? WoltColors.primary
                                                      : WoltColors.background,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: isSelected
                                                        ? WoltColors.primary
                                                        : WoltColors.border,
                                                  ),
                                                ),
                                                child: Text(
                                                  tip == 0 ? 'Без' : '$tip ₽',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                    color: isSelected
                                                        ? Colors.white
                                                        : WoltColors.textMain,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
// Онлайн-оплата при оформлении (как в Самокате)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: WoltColors.border),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: WoltColors.primaryLight,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.credit_card_rounded,
                                        color: WoltColors.primary,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Онлайн-оплата картой',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'Оплата списывается сразу при оформлении заказа',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: WoltColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: WoltColors.primary,
                                      size: 22,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
// Детализация чека Wolt
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: WoltColors.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: WoltColors.border),
                                ),
                                child: Column(
                                  children: [
                                    _receiptRow(
                                      'Товары (${cartState.totalQuantity} шт.)',
                                      '${cartState.totalAmount.toInt()} ₽',
                                    ),
                                    const SizedBox(height: 8),
                                    _receiptRow(
                                      'Доставка курьером',
                                      'Бесплатно',
                                      valueColor: WoltColors.statusReadyText,
                                    ),
                                    if (_courierTip > 0) ...[
                                      const SizedBox(height: 8),
                                      _receiptRow(
                                        'Чаевые курьеру',
                                        '$_courierTip ₽',
                                      ),
                                    ],
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 12),
                                      child: Divider(
                                        height: 1,
                                        color: WoltColors.border,
                                      ),
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Итого к оплате',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          '$grandTotal ₽',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: WoltColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
// Фирменная кнопка оплаты в момент заказа
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        decoration: const BoxDecoration(
                          color: WoltColors.surface,
                          border:
                              Border(top: BorderSide(color: WoltColors.border)),
                        ),
                        child: SafeArea(
                          child: SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: WoltColors.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => _submitOrder(context, cartState),
                              child: Text(
                                'Оплатить онлайн • $grandTotal ₽',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _receiptRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: WoltColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: valueColor ?? WoltColors.textMain,
          ),
        ),
      ],
    );
  }
}
