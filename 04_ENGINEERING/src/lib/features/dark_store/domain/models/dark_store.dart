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
  final double freeDeliveryThreshold;
  final int busyExtraMinutes;
  final DateTime? busyUntil;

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
    this.freeDeliveryThreshold = 1000.0,
    this.busyExtraMinutes = 0,
    this.busyUntil,
  });

  bool get isBusyNow =>
      busyExtraMinutes > 0 &&
      busyUntil != null &&
      busyUntil!.isAfter(DateTime.now());

  int get estimatedDeliveryMin => 15 + (isBusyNow ? busyExtraMinutes : 0);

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
      freeDeliveryThreshold:
          (json['free_delivery_threshold'] as num?)?.toDouble() ?? 1000.0,
      busyExtraMinutes: (json['busy_extra_minutes'] as num?)?.toInt() ?? 0,
      busyUntil: json['busy_until'] != null
          ? DateTime.tryParse(json['busy_until'].toString())?.toLocal()
          : null,
    );
  }
}
