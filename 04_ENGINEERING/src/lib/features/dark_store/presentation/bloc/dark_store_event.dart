import '../../domain/models/saved_address.dart';

abstract class DarkStoreEvent {
  const DarkStoreEvent();
}

class ResolveDarkStoreRequested extends DarkStoreEvent {
  const ResolveDarkStoreRequested();
}

class AddSavedAddressRequested extends DarkStoreEvent {
  final SavedAddress address;
  const AddSavedAddressRequested(this.address);
}

class SelectSavedAddressRequested extends DarkStoreEvent {
  final String addressId;
  const SelectSavedAddressRequested(this.addressId);
}

class DeleteSavedAddressRequested extends DarkStoreEvent {
  final String addressId;
  const DeleteSavedAddressRequested(this.addressId);
}
