class SavedAddress {
  final String id;
  final String label; // 'Дом', 'Работа', 'Другое'
  final String address;
  final String comment;
  final double latitude;
  final double longitude;

  const SavedAddress({
    required this.id,
    required this.label,
    required this.address,
    this.comment = '',
    this.latitude = 62.5477,
    this.longitude = 113.9809,
  });
}
