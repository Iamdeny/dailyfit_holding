import '../../domain/models/dark_store.dart';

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

  const DarkStoreLoaded(this.darkStore);
}

class DarkStoreError extends DarkStoreState {
  final String message;

  const DarkStoreError(this.message);
}
