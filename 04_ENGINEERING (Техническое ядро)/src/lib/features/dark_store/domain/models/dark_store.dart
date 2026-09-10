class DarkStore {
  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final int deliveryRadiusM;

  const DarkStore({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.deliveryRadiusM,
  });

  factory DarkStore.fromJson(
    Map<String, dynamic> json,
  ) {
    return DarkStore(
      id: json['id'] as String,
      name: json['name'] as String,
      address: json['address'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      distanceMeters: (json['distance_meters'] as num).toDouble(),
      deliveryRadiusM: (json['delivery_radius_m'] as num).toInt(),
    );
  }
}
