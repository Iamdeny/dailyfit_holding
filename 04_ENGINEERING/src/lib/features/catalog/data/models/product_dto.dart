class ProductDto {
  final String id;
  final String name;
  final String description;
  final String category;
  final double price;
  final String? imageUrl;
  final int availableQuantity;
  final bool isAvailable;

  const ProductDto({
    required this.id,
    required this.name,
    this.description = '',
    this.category = '',
    required this.price,
    this.imageUrl,
    required this.availableQuantity,
    required this.isAvailable,
  });

  factory ProductDto.fromJson(Map<String, dynamic> json) {
    final rawQty = json['available_quantity'] ?? json['quantity'] ?? 0;
    final parsedQty =
        rawQty is num ? rawQty.toInt() : int.tryParse(rawQty.toString()) ?? 0;

    return ProductDto(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      imageUrl: json['image_url']?.toString(),
      availableQuantity: parsedQty,
      isAvailable: json['is_available'] as bool? ?? (parsedQty > 0),
    );
  }
}
