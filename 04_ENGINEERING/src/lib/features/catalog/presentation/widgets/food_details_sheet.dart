import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/responsive.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../domain/models/food_item.dart';

class FoodDetailsSheet extends StatelessWidget {
  final FoodItem item;

  const FoodDetailsSheet({
    super.key,
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    final res = Responsive(context);

    return SafeArea(
      child: SingleChildScrollView(
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          padding: EdgeInsets.all(res.padding(20.0)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              SizedBox(height: res.padding(16)),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  item.imageUrl,
                  height: res.isSmallPhone ? 150 : 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: res.isSmallPhone ? 150 : 200,
                    color: Colors.grey.shade200,
                    child: const Icon(
                      Icons.fastfood,
                      size: 60,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
              SizedBox(height: res.padding(16)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: TextStyle(
                        fontSize: res.fontSize(22),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '${item.price.toInt()} ₽',
                    style: TextStyle(
                      fontSize: res.fontSize(22),
                      fontWeight: FontWeight.bold,
                      color: Colors.orangeAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                item.description,
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: res.fontSize(14),
                ),
              ),
              SizedBox(height: res.padding(20)),
              Text(
                'Пищевая ценность на 100г',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: res.fontSize(14),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNutrientChip('Ккал', '240', res),
                  _buildNutrientChip('Белки', '12г', res),
                  _buildNutrientChip('Жиры', '8г', res),
                  _buildNutrientChip('Углеводы', '30г', res),
                ],
              ),
              SizedBox(height: res.padding(24)),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    HapticFeedback.mediumImpact();

                    context.read<CartBloc>().add(
                          AddFoodToCart(item),
                        );

                    Navigator.pop(context);

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${item.name} добавлен в корзину',
                        ),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  child: Text(
                    'Добавить в корзину',
                    style: TextStyle(
                      fontSize: res.fontSize(16),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNutrientChip(
    String label,
    String value,
    Responsive res,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: res.padding(12),
        vertical: res.padding(8),
      ),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: res.fontSize(14),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey,
              fontSize: res.fontSize(11),
            ),
          ),
        ],
      ),
    );
  }
}
