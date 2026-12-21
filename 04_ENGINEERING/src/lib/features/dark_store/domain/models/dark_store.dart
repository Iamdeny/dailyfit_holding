class DarkStore {
  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double deliveryRadiusKm;
  final bool isActive;
  final String openTime;
  final String closeTime;

  const DarkStore({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.deliveryRadiusKm,
    required this.isActive,
    this.openTime = '',
    this.closeTime = '',
  });

  factory DarkStore.fromJson(Map<String, dynamic> json) {
    return DarkStore(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      deliveryRadiusKm: (json['delivery_radius_km'] as num?)?.toDouble() ?? 5.0,
      isActive: json['is_active'] as bool? ?? true,
      openTime: json['open_time']?.toString() ?? '',
      closeTime: json['close_time']?.toString() ?? '',
    );
  }
}
