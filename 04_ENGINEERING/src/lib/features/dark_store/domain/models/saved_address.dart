class SavedAddress {
  final String id;
  final String label;
  final String streetHouse;
  final String apartment;
  final String entrance;
  final String floor;
  final String intercom;
  final String courierNote;
  final double latitude;
  final double longitude;

  const SavedAddress({
    required this.id,
    required this.label,
    required this.streetHouse,
    this.apartment = '',
    this.entrance = '',
    this.floor = '',
    this.intercom = '',
    this.courierNote = '',
    this.latitude = 62.5477,
    this.longitude = 113.9809,
  });

  String get address {
    final apt = apartment.trim();
    if (apt.isEmpty) return streetHouse.trim();
    return '${streetHouse.trim()}, кв. $apt';
  }

  String get comment {
    final parts = <String>[];
    if (entrance.trim().isNotEmpty) parts.add('${entrance.trim()} подъезд');
    if (floor.trim().isNotEmpty) parts.add('${floor.trim()} этаж');
    if (intercom.trim().isNotEmpty) parts.add('домофон ${intercom.trim()}');
    if (courierNote.trim().isNotEmpty) parts.add(courierNote.trim());
    return parts.join(', ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'streetHouse': streetHouse,
        'apartment': apartment,
        'entrance': entrance,
        'floor': floor,
        'intercom': intercom,
        'courierNote': courierNote,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory SavedAddress.fromJson(Map<String, dynamic> json) => SavedAddress(
        id: json['id']?.toString() ?? '',
        label: json['label']?.toString() ?? 'Дом',
        streetHouse: json['streetHouse']?.toString() ?? '',
        apartment: json['apartment']?.toString() ?? '',
        entrance: json['entrance']?.toString() ?? '',
        floor: json['floor']?.toString() ?? '',
        intercom: json['intercom']?.toString() ?? '',
        courierNote: json['courierNote']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 62.5477,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 113.9809,
      );
}
