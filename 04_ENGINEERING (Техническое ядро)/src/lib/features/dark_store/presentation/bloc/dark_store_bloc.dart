import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/location_service.dart';
import '../../data/dark_store_repository.dart';
import 'dark_store_event.dart';
import 'dark_store_state.dart';

class DarkStoreBloc extends Bloc<DarkStoreEvent, DarkStoreState> {
  final LocationService locationService;
  final DarkStoreRepository repository;

  DarkStoreBloc({
    required this.locationService,
    required this.repository,
  }) : super(const DarkStoreInitial()) {
    on<ResolveDarkStoreRequested>(
      _onResolve,
    );
  }

  Future<void> _onResolve(
    ResolveDarkStoreRequested event,
    Emitter<DarkStoreState> emit,
  ) async {
    emit(const DarkStoreLoading());

    try {
      final position = await locationService.getCurrentPosition();

      final darkStore = await repository.findNearest(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      emit(
        DarkStoreLoaded(darkStore),
      );
    } catch (e) {
      emit(
        DarkStoreError(e.toString()),
      );
    }
  }
}
