import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/location_service.dart';
import '../../data/dark_store_repository.dart';
import '../../domain/models/saved_address.dart';
import 'dark_store_event.dart';
import 'dark_store_state.dart';

class DarkStoreBloc extends Bloc<DarkStoreEvent, DarkStoreState> {
  final LocationService locationService;
  final DarkStoreRepository repository;

  static const double _mirnyLat = 62.5477;
  static const double _mirnyLon = 113.9809;

  DarkStoreBloc({
    required this.locationService,
    required this.repository,
  }) : super(const DarkStoreInitial()) {
    on<ResolveDarkStoreRequested>(_onResolve);
    on<AddSavedAddressRequested>(_onAddAddress);
    on<SelectSavedAddressRequested>(_onSelectAddress);
    on<DeleteSavedAddressRequested>(_onDeleteAddress);
  }

  Future<void> _onAddAddress(
    AddSavedAddressRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    final current = state;
    final existing = current is DarkStoreLoaded
        ? List<SavedAddress>.from(current.savedAddresses)
        : <SavedAddress>[];

    existing.removeWhere((a) => a.id == event.address.id);
    existing.insert(0, event.address);

    try {
      final store = await repository.findNearest(
        latitude: event.address.latitude,
        longitude: event.address.longitude,
      );
      emit(
        DarkStoreLoaded(
          store,
          savedAddresses: existing,
          activeAddress: event.address,
        ),
      );
    } catch (e) {
      if (current is DarkStoreLoaded) {
        emit(
          DarkStoreLoaded(
            current.darkStore,
            savedAddresses: existing,
            activeAddress: event.address,
          ),
        );
      } else {
        emit(DarkStoreError(e.toString()));
      }
    }
  }

  Future<void> _onSelectAddress(
    SelectSavedAddressRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    final current = state;
    if (current is! DarkStoreLoaded) return;

    final found = current.savedAddresses.where((a) => a.id == event.addressId);
    if (found.isEmpty) return;
    final selected = found.first;

    try {
      final store = await repository.findNearest(
        latitude: selected.latitude,
        longitude: selected.longitude,
      );
      emit(
        DarkStoreLoaded(
          store,
          savedAddresses: current.savedAddresses,
          activeAddress: selected,
        ),
      );
    } catch (_) {
      emit(
        DarkStoreLoaded(
          current.darkStore,
          savedAddresses: current.savedAddresses,
          activeAddress: selected,
        ),
      );
    }
  }

  void _onDeleteAddress(
    DeleteSavedAddressRequested event,
    Emitter<DarkStoreState> emit,
  ) {
    final current = state;
    if (current is! DarkStoreLoaded) return;

    final updated =
        current.savedAddresses.where((a) => a.id != event.addressId).toList();
    final nextActive = current.activeAddress?.id == event.addressId
        ? (updated.isNotEmpty ? updated.first : null)
        : current.activeAddress;

    emit(
      DarkStoreLoaded(
        current.darkStore,
        savedAddresses: updated,
        activeAddress: nextActive,
      ),
    );
  }

  Future<void> _onResolve(
    ResolveDarkStoreRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    final prevList = state is DarkStoreLoaded
        ? (state as DarkStoreLoaded).savedAddresses
        : const <SavedAddress>[];
    final prevActive = state is DarkStoreLoaded
        ? (state as DarkStoreLoaded).activeAddress
        : null;

    emit(const DarkStoreLoading());

    double lat = prevActive?.latitude ?? _mirnyLat;
    double lon = prevActive?.longitude ?? _mirnyLon;

    if (prevActive == null) {
      try {
        final position = await locationService
            .getCurrentPosition()
            .timeout(const Duration(seconds: 4));

        if (position.latitude > 55 &&
            position.latitude < 72 &&
            position.longitude > 105 &&
            position.longitude < 160) {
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
          savedAddresses: prevList,
          activeAddress: prevActive,
        ),
      );
    } catch (e) {
      emit(DarkStoreError(e.toString()));
    }
  }
}
