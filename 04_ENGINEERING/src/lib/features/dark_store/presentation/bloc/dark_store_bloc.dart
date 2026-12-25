import 'dart:async';
import 'dart:convert';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/location_service.dart';
import '../../../../core/services/realtime_sse_service.dart';
import '../../data/dark_store_repository.dart';
import '../../domain/models/saved_address.dart';
import 'dark_store_event.dart';
import 'dark_store_state.dart';
import 'package:flutter/foundation.dart';

class DarkStoreBloc extends Bloc<DarkStoreEvent, DarkStoreState> {
  final LocationService locationService;
  final DarkStoreRepository repository;
  RealtimeSseService? _sse;

  static const double _mirnyLat = 62.5477;
  static const double _mirnyLon = 113.9809;
  static const String _prefsListKey = 'saved_addresses_v1';
  static const String _prefsActiveIdKey = 'active_address_id_v1';

  DarkStoreBloc({
    required this.locationService,
    required this.repository,
  }) : super(const DarkStoreInitial()) {
    on<ResolveDarkStoreRequested>(_onResolve);
    on<AddSavedAddressRequested>(_onAddAddress);
    on<SelectSavedAddressRequested>(_onSelectAddress);
    on<DeleteSavedAddressRequested>(_onDeleteAddress);

    _sse = RealtimeSseService(
      streamUrl: '${repository.baseUrl}/api/v1/events/stream',
      onEvent: (event) {
        if (event.type == 'dark_store.updated') {
          final current = state;
          if (current is DarkStoreLoaded &&
              event.darkStoreId.isNotEmpty &&
              current.darkStore.id != event.darkStoreId) {
            return;
          }
          add(const ResolveDarkStoreRequested());
        }
      },
    )..start();
  }

  @override
  Future<void> close() {
    _sse?.dispose();
    return super.close();
  }

  List<SavedAddress> get _currentSaved {
    final s = state;
    if (s is DarkStoreLoaded) return s.savedAddresses;
    if (s is DarkStoreError) return s.savedAddresses;
    return const [];
  }

  SavedAddress? get _currentActive {
    final s = state;
    if (s is DarkStoreLoaded) return s.activeAddress;
    if (s is DarkStoreError) return s.activeAddress;
    return null;
  }

  Future<void> _persist(List<SavedAddress> list, String? activeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(list.map((e) => e.toJson()).toList());
      await prefs.setString(_prefsListKey, encoded);
      if (activeId != null && activeId.isNotEmpty) {
        await prefs.setString(_prefsActiveIdKey, activeId);
      } else {
        await prefs.remove(_prefsActiveIdKey);
      }
    } catch (_) {}
  }

  Future<(List<SavedAddress>, SavedAddress?)> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsListKey);
      if (raw == null || raw.isEmpty) return (const <SavedAddress>[], null);
      final decoded = jsonDecode(raw) as List;
      final list = decoded
          .map(
              (e) => SavedAddress.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final activeId = prefs.getString(_prefsActiveIdKey);
      SavedAddress? active;
      if (activeId != null) {
        final found = list.where((a) => a.id == activeId);
        if (found.isNotEmpty) active = found.first;
      }
      active ??= list.isNotEmpty ? list.first : null;
      return (list, active);
    } catch (_) {
      return (const <SavedAddress>[], null);
    }
  }

  Future<void> _onAddAddress(
    AddSavedAddressRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    debugPrint(
        'DARK_STORE_BLOC: получено AddSavedAddressRequested -> ${event.address.address}');
    final existing = List<SavedAddress>.from(_currentSaved);
    existing.removeWhere((a) => a.id == event.address.id);
    existing.insert(0, event.address);
    await _persist(existing, event.address.id);

    try {
      final store = await repository.findNearest(
        latitude: event.address.latitude,
        longitude: event.address.longitude,
      );
      debugPrint(
          'DARK_STORE_BLOC: эмитим DarkStoreLoaded с activeAddress -> ${event.address.address}');
      emit(
        DarkStoreLoaded(
          store,
          savedAddresses: existing,
          activeAddress: event.address,
        ),
      );
    } catch (e) {
      debugPrint(
          'DARK_STORE_BLOC: склад закрыт ($e), эмитим DarkStoreError с activeAddress -> ${event.address.address}');
      emit(
        DarkStoreError(
          'В настоящее время все дарксторы закрыты',
          savedAddresses: existing,
          activeAddress: event.address,
        ),
      );
    }
  }

  Future<void> _onSelectAddress(
    SelectSavedAddressRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    final list = _currentSaved;
    final found = list.where((a) => a.id == event.addressId);
    if (found.isEmpty) return;
    final selected = found.first;
    await _persist(list, selected.id);

    try {
      final store = await repository.findNearest(
        latitude: selected.latitude,
        longitude: selected.longitude,
      );
      emit(
        DarkStoreLoaded(
          store,
          savedAddresses: list,
          activeAddress: selected,
        ),
      );
    } catch (_) {
      emit(
        DarkStoreError(
          'В настоящее время все дарксторы закрыты',
          savedAddresses: list,
          activeAddress: selected,
        ),
      );
    }
  }

  Future<void> _onDeleteAddress(
    DeleteSavedAddressRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    final updated =
        _currentSaved.where((a) => a.id != event.addressId).toList();
    final nextActive = _currentActive?.id == event.addressId
        ? (updated.isNotEmpty ? updated.first : null)
        : _currentActive;

    await _persist(updated, nextActive?.id);

    final s = state;
    if (s is DarkStoreLoaded) {
      emit(
        DarkStoreLoaded(
          s.darkStore,
          savedAddresses: updated,
          activeAddress: nextActive,
        ),
      );
    } else {
      emit(
        DarkStoreError(
          'В настоящее время все дарксторы закрыты',
          savedAddresses: updated,
          activeAddress: nextActive,
        ),
      );
    }
  }

  Future<void> _onResolve(
    ResolveDarkStoreRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    if (state is! DarkStoreLoaded) {
      emit(const DarkStoreLoading());
    }

    final (savedList, activeAddr) = await _restore();

    double lat = activeAddr?.latitude ?? _mirnyLat;
    double lon = activeAddr?.longitude ?? _mirnyLon;

    if (activeAddr == null) {
      try {
        final position = await locationService
            .getCurrentPosition()
            .timeout(const Duration(seconds: 4));

        if (position.latitude > 62.48 &&
            position.latitude < 62.62 &&
            position.longitude > 113.88 &&
            position.longitude < 114.08) {
          lat = position.latitude;
          lon = position.longitude;
        }
      } catch (_) {}
    }

    try {
      final darkStore = await repository.findNearest(
        latitude: lat,
        longitude: lon,
      );

      emit(
        DarkStoreLoaded(
          darkStore,
          savedAddresses: savedList,
          activeAddress: activeAddr,
        ),
      );
    } catch (_) {
      emit(
        DarkStoreError(
          'В настоящее время все дарксторы закрыты',
          savedAddresses: savedList,
          activeAddress: activeAddr,
        ),
      );
    }
  }
}
