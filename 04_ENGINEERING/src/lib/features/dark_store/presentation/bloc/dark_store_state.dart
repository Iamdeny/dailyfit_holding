import '../../domain/models/dark_store.dart';
import '../../domain/models/saved_address.dart';

abstract class DarkStoreState {
  const DarkStoreState();
}

class DarkStoreInitial extends DarkStoreState {
  const DarkStoreInitial();
}

class DarkStoreLoading extends DarkStoreState {
  const DarkStoreLoading();
}

class DarkStoreLoaded extends DarkStoreState {
  final DarkStore darkStore;
  final List<SavedAddress> savedAddresses;
  final SavedAddress? activeAddress;

  const DarkStoreLoaded(
    this.darkStore, {
    this.savedAddresses = const [],
    this.activeAddress,
  });
}

class DarkStoreError extends DarkStoreState {
  final String message;
  final List<SavedAddress> savedAddresses;
  final SavedAddress? activeAddress;

  const DarkStoreError(
    this.message, {
    this.savedAddresses = const [],
    this.activeAddress,
  });
}
