import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../dark_store/domain/models/saved_address.dart';

class AddressMapPickerPage extends StatefulWidget {
  final SavedAddress? initial;

  const AddressMapPickerPage({super.key, this.initial});

  @override
  State<AddressMapPickerPage> createState() => _AddressMapPickerPageState();
}

class _AddressMapPickerPageState extends State<AddressMapPickerPage> {
  final MapController _mapController = MapController();
  late LatLng _center;
  Timer? _debounce;

  late final TextEditingController _streetCtrl;
  late final TextEditingController _aptCtrl;
  late final TextEditingController _entranceCtrl;
  late final TextEditingController _floorCtrl;
  late final TextEditingController _intercomCtrl;
  late final TextEditingController _noteCtrl;

  String _selectedLabel = 'Дом';
  bool _isGeocoding = false;
  bool _isLocatingGps = false;

  @override
  void initState() {
    super.initState();
    _center = LatLng(
      widget.initial?.latitude ?? 62.5477,
      widget.initial?.longitude ?? 113.9809,
    );
    _selectedLabel = widget.initial?.label ?? 'Дом';
    _streetCtrl = TextEditingController(
      text: widget.initial?.streetHouse ?? 'г. Мирный, ул. Тихонова, 7',
    );
    _aptCtrl = TextEditingController(text: widget.initial?.apartment ?? '');
    _entranceCtrl = TextEditingController(text: widget.initial?.entrance ?? '');
    _floorCtrl = TextEditingController(text: widget.initial?.floor ?? '');
    _intercomCtrl = TextEditingController(text: widget.initial?.intercom ?? '');
    _noteCtrl = TextEditingController(text: widget.initial?.courierNote ?? '');

    if (widget.initial == null) {
      _reverseGeocode(_center);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _mapController.dispose();
    _streetCtrl.dispose();
    _aptCtrl.dispose();
    _entranceCtrl.dispose();
    _floorCtrl.dispose();
    _intercomCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _onMapPositionChanged(MapCamera camera, bool hasGesture) {
    _center = camera.center;
    if (!hasGesture) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 550), () {
      if (mounted) _reverseGeocode(_center);
    });
  }

  Future<void> _reverseGeocode(LatLng point) async {
    setState(() => _isGeocoding = true);
    try {
      final uri = Uri.parse(
        'https://openstreetmap.org{point.latitude}&lon=${point.longitude}&zoom=18&addressdetails=1&accept-language=ru',
      );
      final res = await http.get(uri, headers: {
        'User-Agent': 'DailyFoodMirny/1.0',
      }).timeout(const Duration(seconds: 5));

      if (res.statusCode == 200 && mounted) {
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
        final addr = (data['address'] as Map?) ?? {};
        final city =
            addr['city'] ?? addr['town'] ?? addr['village'] ?? 'г. Мирный';
        final road = (addr['road'] ?? addr['pedestrian'] ?? '').toString();
        final house = (addr['house_number'] ?? '').toString();

        if (road.isNotEmpty) {
          _streetCtrl.text =
              house.isNotEmpty ? '$city, $road, $house' : '$city, $road';
        }
      }
    } catch (_) {
      // Оставляем текущий текст, если сеть недоступна
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  Future<void> _moveToCurrentGps() async {
    setState(() => _isLocatingGps = true);
    try {
      final pos = await getIt<LocationService>()
          .getCurrentPosition()
          .timeout(const Duration(seconds: 6));

      final target = (pos.latitude > 55 &&
              pos.latitude < 72 &&
              pos.longitude > 105 &&
              pos.longitude < 160)
          ? LatLng(pos.latitude, pos.longitude)
          : const LatLng(62.5477, 113.9809);

      _center = target;
      _mapController.move(target, 17);
      await _reverseGeocode(target);
    } catch (_) {
      const fallback = LatLng(62.5477, 113.9809);
      _center = fallback;
      _mapController.move(fallback, 16);
    } finally {
      if (mounted) setState(() => _isLocatingGps = false);
    }
  }

  InputDecoration _fieldStyle(String label, {String? hint, IconData? icon}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon != null ? Icon(icon, size: 19) : null,
      filled: true,
      fillColor: WoltColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }

  void _saveAndClose() {
    final street = _streetCtrl.text.trim();
    if (street.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Укажите улицу и номер дома')),
      );
      return;
    }

    final saved = SavedAddress(
      id: widget.initial?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      label: _selectedLabel,
      streetHouse: street,
      apartment: _aptCtrl.text.trim(),
      entrance: _entranceCtrl.text.trim(),
      floor: _floorCtrl.text.trim(),
      intercom: _intercomCtrl.text.trim(),
      courierNote: _noteCtrl.text.trim(),
      latitude: _center.latitude,
      longitude: _center.longitude,
    );

    Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WoltColors.background,
      appBar: AppBar(
        backgroundColor: WoltColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Укажите точку на карте',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      ),
      body: Column(
        children: [
          // Верхняя часть: интерактивная карта с фиксированным центральным пином
          Expanded(
            flex: 5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _center,
                    initialZoom: 16.5,
                    onPositionChanged: _onMapPositionChanged,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://openstreetmap.org{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.dailyfood.app',
                    ),
                  ],
                ),
                // Фиксированный пин в центре карты
                IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: WoltColors.textMain,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _isGeocoding ? 'Определяем дом...' : 'Сюда привезём',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.location_on,
                        size: 46,
                        color: WoltColors.primary,
                      ),
                      const SizedBox(height: 22),
                    ],
                  ),
                ),
                // Кнопка центрирования по GPS
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton.small(
                    heroTag: 'gps_btn',
                    backgroundColor: WoltColors.surface,
                    foregroundColor: WoltColors.primary,
                    onPressed: _isLocatingGps ? null : _moveToCurrentGps,
                    child: _isLocatingGps
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),

          // Нижняя форма деталей адреса (сетка 2×2 — всё читается свободно)
          Expanded(
            flex: 6,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: WoltColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 12,
                    offset: Offset(0, -3),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: WoltColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Row(
                      children: ['Дом', 'Работа', 'Другое'].map((lbl) {
                        final active = _selectedLabel == lbl;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(lbl),
                            selected: active,
                            selectedColor: WoltColors.primary,
                            backgroundColor: WoltColors.background,
                            labelStyle: TextStyle(
                              color:
                                  active ? Colors.white : WoltColors.textMain,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedLabel = lbl),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 12),
                    TextField(
                      controller: _streetCtrl,
                      decoration: _fieldStyle(
                        'Улица и номер дома',
                        hint: 'г. Мирный, ул. Тихонова, 7',
                        icon: Icons.location_on_outlined,
                      ),
                    ),
                    const SizedBox(height: 10),
// Ряд 1: Квартира/офис + Подъезд
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _aptCtrl,
                            decoration: _fieldStyle('Кв. / офис'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _entranceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: _fieldStyle('Подъезд'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
// Ряд 2: Этаж + Домофон
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _floorCtrl,
                            keyboardType: TextInputType.number,
                            decoration: _fieldStyle('Этаж'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _intercomCtrl,
                            decoration: _fieldStyle('Код домофона'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _noteCtrl,
                      decoration: _fieldStyle(
                        'Комментарий курьеру',
                        hint: 'Например: оставить у двери',
                        icon: Icons.chat_bubble_outline,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: WoltColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _saveAndClose,
                        child: const Text(
                          'Подтвердить адрес',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
