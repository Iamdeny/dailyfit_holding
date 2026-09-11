// lib/features/catalog/data/models/product_dto.dart
class ProductDto {
  final String id;
  final String name;
  final double price;
  final String? imageUrl;
  final int availableQuantity;
  final bool isAvailable;

  const ProductDto({
    required this.id,
    required this.name,
    required this.price,
    this.imageUrl,
    required this.availableQuantity,
    required this.isAvailable,
  });

  factory ProductDto.fromJson(Map<String, dynamic> json) {
    return ProductDto(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      imageUrl: json['image_url'] as String?,
      availableQuantity: json['available_quantity'] as int? ?? 0,
      isAvailable: json['is_available'] as bool? ?? false,
    );
  }
}
