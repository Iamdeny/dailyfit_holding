import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:yandex_mapkit/yandex_mapkit.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/wolt_colors.dart';
import '../../../../core/widgets/wolt_toast.dart';
import '../../../dark_store/domain/models/saved_address.dart';
import '../../../dark_store/presentation/bloc/dark_store_bloc.dart';
import '../../../dark_store/presentation/bloc/dark_store_event.dart';

class AddressMapPickerPage extends StatefulWidget {
  final SavedAddress? initial;

  const AddressMapPickerPage({super.key, this.initial});

  @override
  State<AddressMapPickerPage> createState() => _AddressMapPickerPageState();
}

class _AddressMapPickerPageState extends State<AddressMapPickerPage> {
  static const double _mirnyLat = 62.5477;
  static const double _mirnyLon = 113.9809;

  YandexMapController? _mapController;
  late Point _center;
  int _webZoom = 16;
  Timer? _debounce;
  Timer? _searchDebounce;

  late final TextEditingController _streetCtrl;
  late final TextEditingController _aptCtrl;
  late final TextEditingController _entranceCtrl;
  late final TextEditingController _floorCtrl;
  late final TextEditingController _intercomCtrl;
  late final TextEditingController _noteCtrl;

  String _selectedLabel = 'Дом';
  bool _isGeocoding = false;
  bool _isLocatingGps = false;
  String? _statusHint;
  List<Map<String, dynamic>> _suggestions = [];

  bool get _useNativeYandexMap =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool _isInsideMirny(double lat, double lon) {
    return lat > 62.48 && lat < 62.62 && lon > 113.88 && lon < 114.08;
  }

  @override
  void initState() {
    super.initState();
    final initLat = widget.initial?.latitude;
    final initLon = widget.initial?.longitude;
    if (initLat != null &&
        initLon != null &&
        _isInsideMirny(initLat, initLon)) {
      _center = Point(latitude: initLat, longitude: initLon);
    } else {
      _center = const Point(latitude: _mirnyLat, longitude: _mirnyLon);
    }

    _selectedLabel = widget.initial?.label ?? 'Дом';
    _streetCtrl = TextEditingController(
      text: widget.initial?.streetHouse ?? 'г. Мирный, ул. Тихонова, 7',
    );
    _aptCtrl = TextEditingController(text: widget.initial?.apartment ?? '');
    _entranceCtrl = TextEditingController(text: widget.initial?.entrance ?? '');
    _floorCtrl = TextEditingController(text: widget.initial?.floor ?? '');
    _intercomCtrl = TextEditingController(text: widget.initial?.intercom ?? '');
    _noteCtrl = TextEditingController(text: widget.initial?.courierNote ?? '');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchDebounce?.cancel();
    _streetCtrl.dispose();
    _aptCtrl.dispose();
    _entranceCtrl.dispose();
    _floorCtrl.dispose();
    _intercomCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _reverseGeocode(Point point) async {
    setState(() {
      _isGeocoding = true;
      _suggestions = [];
    });

    String? resolvedAddress;

    // 1. Нативный геокодер Яндекс MapKit (только на мобильных устройствах)
    if (_useNativeYandexMap) {
      try {
        final (_, resultFuture) = await YandexSearch.searchByPoint(
          point: point,
          zoom: 18,
          searchOptions: const SearchOptions(
            searchType: SearchType.geo,
            geometry: false,
          ),
        );
        final result = await resultFuture;
        final items = result.items ?? [];
        if (items.isNotEmpty) {
          final top = items.first;
          final meta = top.toponymMetadata?.address;
          final formatted = meta?.formattedAddress ?? top.name;
          if (formatted.isNotEmpty) {
            resolvedAddress = formatted
                .replaceFirst('Россия, ', '')
                .replaceFirst('Республика Саха (Якутия), ', '');
          }
        }
      } catch (_) {}
    }

    // 2. Резервный геокодер по координатам (работает и в браузере, и на Android/iOS)
    if (resolvedAddress == null || resolvedAddress.isEmpty) {
      try {
        final uri = Uri.https(
          'nominatim.openstreetmap.org',
          '/reverse',
          {
            'format': 'jsonv2',
            'lat': point.latitude.toString(),
            'lon': point.longitude.toString(),
            'zoom': '18',
            'addressdetails': '1',
            'accept-language': 'ru',
          },
        );
        final res = await http.get(uri, headers: {
          'User-Agent': 'DailyFoodMirny/1.0 (contact@dailyfood.local)',
        }).timeout(const Duration(seconds: 5));

        if (res.statusCode == 200) {
          final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
          final addr = (data['address'] as Map?) ?? {};
          final road = (addr['road'] ?? addr['pedestrian'] ?? '').toString();
          final house = (addr['house_number'] ?? '').toString();

          if (road.isNotEmpty) {
            resolvedAddress = house.isNotEmpty
                ? 'г. Мирный, $road, $house'
                : 'г. Мирный, $road';
          }
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _isGeocoding = false;
      if (resolvedAddress != null && resolvedAddress.isNotEmpty) {
        _streetCtrl.text = resolvedAddress;
        _statusHint = null;
      } else {
        _statusHint =
            'Точка в г. Мирный (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}) — уточните дом вручную';
      }
    });
  }

  void _onStreetTyped(String query) {
    _searchDebounce?.cancel();
    final q = query.trim();
    if (q.length < 3) {
      setState(() => _suggestions = []);
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      try {
        final uri = Uri.https(
          'nominatim.openstreetmap.org',
          '/search',
          {
            'format': 'jsonv2',
            'q': q.toLowerCase().contains('мирн') ? q : 'Мирный Якутия $q',
            'addressdetails': '1',
            'limit': '5',
            'accept-language': 'ru',
          },
        );
        final res = await http.get(uri, headers: {
          'User-Agent': 'DailyFoodMirny/1.0 (contact@dailyfood.local)',
        }).timeout(const Duration(seconds: 5));

        if (res.statusCode == 200 && mounted) {
          final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
          final parsed = <Map<String, dynamic>>[];
          for (final item in list) {
            final m = item as Map;
            final addr = (m['address'] as Map?) ?? {};
            final road = (addr['road'] ?? addr['pedestrian'] ?? '').toString();
            final house = (addr['house_number'] ?? '').toString();
            final title = road.isNotEmpty
                ? (house.isNotEmpty
                    ? 'г. Мирный, $road, $house'
                    : 'г. Мирный, $road')
                : (m['display_name']?.toString() ?? '');
            final lat = double.tryParse(m['lat']?.toString() ?? '');
            final lon = double.tryParse(m['lon']?.toString() ?? '');
            if (title.isNotEmpty &&
                lat != null &&
                lon != null &&
                _isInsideMirny(lat, lon)) {
              parsed.add({'title': title, 'lat': lat, 'lon': lon});
            }
          }
          setState(() => _suggestions = parsed);
        }
      } catch (_) {}
    });
  }

  Future<void> _moveToPoint(Point target, {double zoom = 17.5}) async {
    setState(() => _center = target);
    if (_useNativeYandexMap) {
      await _mapController?.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: target, zoom: zoom),
        ),
        animation: const MapAnimation(
          type: MapAnimationType.smooth,
          duration: 0.45,
        ),
      );
    }
  }

  Future<void> _moveToCurrentGps() async {
    setState(() => _isLocatingGps = true);
    try {
      final pos = await getIt<LocationService>()
          .getCurrentPosition()
          .timeout(const Duration(seconds: 5));

      final target = _isInsideMirny(pos.latitude, pos.longitude)
          ? Point(latitude: pos.latitude, longitude: pos.longitude)
          : const Point(latitude: _mirnyLat, longitude: _mirnyLon);

      await _moveToPoint(target, zoom: 17);
      await _reverseGeocode(target);
    } catch (_) {
      const fallback = Point(latitude: _mirnyLat, longitude: _mirnyLon);
      await _moveToPoint(fallback, zoom: 16.5);
      await _reverseGeocode(fallback);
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
      showWoltToast(
        context,
        'Укажите улицу и номер дома',
        icon: Icons.location_off_outlined,
        iconColor: const Color(0xFFB76E00),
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

    try {
      context.read<DarkStoreBloc>().add(AddSavedAddressRequested(saved));
    } catch (_) {}

    Navigator.pop(context);
  }

  /// Интерактивная карта г. Мирный для браузера (Flutter Web) на базе тайлов OpenStreetMap
  Widget _buildWebMirnyMap() {
    final z = _webZoom;
    final n = math.pow(2.0, z).toDouble();
    final latRad = _center.latitude * math.pi / 180.0;
    final xFloat = (_center.longitude + 180.0) / 360.0 * n;
    final yFloat =
        (1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
            2.0 *
            n;

    final centerTileX = xFloat.floor();
    final centerTileY = yFloat.floor();
    final fracX = xFloat - centerTileX;
    final fracY = yFloat - centerTileY;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        const tileSize = 256.0;

        void shiftByPixels(double dx, double dy) {
          final newX = xFloat - dx / tileSize;
          final newY = yFloat - dy / tileSize;
          final newLon = newX / n * 360.0 - 180.0;
          final nPi = math.pi - 2.0 * math.pi * newY / n;
          final newLat = 180.0 /
              math.pi *
              math.atan(0.5 * (math.exp(nPi) - math.exp(-nPi)));

          final clampedLat = newLat.clamp(62.49, 62.61);
          final clampedLon = newLon.clamp(113.89, 114.07);
          setState(() {
            _center = Point(latitude: clampedLat, longitude: clampedLon);
          });
        }

        final tiles = <Widget>[];
        for (int dx = -2; dx <= 2; dx++) {
          for (int dy = -2; dy <= 2; dy++) {
            final tx = centerTileX + dx;
            final ty = centerTileY + dy;
            final left = w / 2 - fracX * tileSize + dx * tileSize;
            final top = h / 2 - fracY * tileSize + dy * tileSize;

            if (left + tileSize < 0 ||
                left > w ||
                top + tileSize < 0 ||
                top > h) {
              continue;
            }

            final tileUrl = Uri(
              scheme: 'https',
              host: 'server.arcgisonline.com',
              path:
                  '/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/$z/$ty/$tx',
            ).toString();

            tiles.add(
              Positioned(
                left: left,
                top: top,
                width: tileSize,
                height: tileSize,
                child: Image.network(
                  tileUrl,
                  headers: const {'User-Agent': 'DailyFitHolding/1.0'},
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, stack) => Container(
                    color: const Color(0xFFE9EEF5),
                  ),
                ),
              ),
            );
          }
        }

        return GestureDetector(
          onPanUpdate: (details) {
            shiftByPixels(details.delta.dx, details.delta.dy);
          },
          onPanEnd: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 300), () {
              if (mounted) _reverseGeocode(_center);
            });
          },
          onTapUp: (details) {
            final local = details.localPosition;
            shiftByPixels(w / 2 - local.dx, h / 2 - local.dy);
            _reverseGeocode(_center);
          },
          child: Stack(
            children: [
              Container(color: const Color(0xFFE9EEF5)),
              ...tiles,
              Positioned(
                left: 12,
                top: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: WoltColors.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: WoltColors.border),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_city_rounded,
                          size: 14, color: WoltColors.primary),
                      SizedBox(width: 5),
                      Text(
                        'г. Мирный • Зона доставки',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: WoltColors.textMain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 16,
                top: 12,
                child: Column(
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'zoom_in_web',
                      backgroundColor: WoltColors.surface,
                      foregroundColor: WoltColors.textMain,
                      onPressed: _webZoom >= 18
                          ? null
                          : () => setState(() => _webZoom++),
                      child: const Icon(Icons.add),
                    ),
                    const SizedBox(height: 6),
                    FloatingActionButton.small(
                      heroTag: 'zoom_out_web',
                      backgroundColor: WoltColors.surface,
                      foregroundColor: WoltColors.textMain,
                      onPressed: _webZoom <= 13
                          ? null
                          : () => setState(() => _webZoom--),
                      child: const Icon(Icons.remove),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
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
          Expanded(
            flex: 5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!_useNativeYandexMap)
                  _buildWebMirnyMap()
                else
                  YandexMap(
                    onMapCreated: (controller) async {
                      _mapController = controller;
                      await controller.moveCamera(
                        CameraUpdate.newCameraPosition(
                          CameraPosition(target: _center, zoom: 17),
                        ),
                      );
                    },
                    onMapTap: (point) async {
                      await _moveToPoint(point, zoom: 17.5);
                      await _reverseGeocode(point);
                    },
                    onCameraPositionChanged:
                        (cameraPosition, reason, finished) {
                      _center = cameraPosition.target;
                      if (finished && reason == CameraUpdateReason.gestures) {
                        _debounce?.cancel();
                        _debounce =
                            Timer(const Duration(milliseconds: 250), () {
                          if (mounted) _reverseGeocode(_center);
                        });
                      }
                    },
                  ),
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
                            showCheckmark: false,
                            label: Text(lbl),
                            selected: active,
                            selectedColor: WoltColors.primary,
                            backgroundColor: WoltColors.background,
                            labelStyle: TextStyle(
                              color:
                                  active ? Colors.white : WoltColors.textMain,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (selected) =>
                                setState(() => _selectedLabel = lbl),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _streetCtrl,
                      onChanged: _onStreetTyped,
                      decoration: _fieldStyle(
                        'Улица и номер дома',
                        hint: 'г. Мирный, ул. Тихонова, 7',
                        icon: Icons.location_on_outlined,
                      ),
                    ),
                    if (_statusHint != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _statusHint!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: WoltColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    if (_suggestions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          color: WoltColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: WoltColors.border),
                        ),
                        child: Column(
                          children: _suggestions.map((s) {
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.place_outlined,
                                  size: 18, color: WoltColors.primary),
                              title: Text(
                                s['title'] as String,
                                style: const TextStyle(fontSize: 13),
                              ),
                              onTap: () async {
                                final pt = Point(
                                  latitude: s['lat'] as double,
                                  longitude: s['lon'] as double,
                                );
                                setState(() {
                                  _streetCtrl.text = s['title'] as String;
                                  _suggestions = [];
                                  _statusHint = null;
                                });
                                await _moveToPoint(pt, zoom: 17.5);
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _aptCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            decoration: _fieldStyle('Кв. / офис'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _entranceCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            decoration: _fieldStyle('Подъезд'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _floorCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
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
