import 'package:flutter/material.dart';
import '../../../../core/theme/wolt_colors.dart';

class TrackingStepper extends StatelessWidget {
  final int currentStep;
  final bool isDelivered;

  const TrackingStepper({
    super.key,
    required this.currentStep,
    required this.isDelivered,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: WoltColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WoltColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Статус заказа',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              if (!isDelivered)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: WoltColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Обновляется онлайн',
                    style: TextStyle(
                      fontSize: 11,
                      color: WoltColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStepRow(
            'Принят складом',
            'Заказ передан сборщику',
            done: currentStep >= 0,
            current: currentStep == 0,
          ),
          _buildStepRow(
            'Собираем продукты',
            'Проверяем свежесть и срок годности',
            done: currentStep >= 1,
            current: currentStep == 1,
          ),
          _buildStepRow(
            'Готов к отправке',
            'Пакет ждёт курьера на полке',
            done: currentStep >= 2,
            current: currentStep == 2,
          ),
          _buildStepRow(
            'Курьер в пути',
            'Везём по адресу доставки',
            done: currentStep >= 3,
            current: currentStep == 3,
          ),
          _buildStepRow(
            'Доставлен',
            'Заказ вручен',
            done: currentStep >= 4,
            current: currentStep == 4,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildStepRow(
    String title,
    String subtitle, {
    required bool done,
    required bool current,
    bool isLast = false,
  }) {
    final activeColor =
        done || current ? WoltColors.primary : WoltColors.border;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? WoltColors.primary : WoltColors.surface,
                border: Border.all(color: activeColor, width: 2.5),
              ),
              child: done
                  ? const Icon(Icons.check, size: 13, color: Colors.white)
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 36,
                color: done ? WoltColors.primary : WoltColors.border,
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight:
                      done || current ? FontWeight.bold : FontWeight.normal,
                  color: done || current
                      ? WoltColors.textMain
                      : WoltColors.textSecondary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                    fontSize: 12, color: WoltColors.textSecondary),
              ),
              if (!isLast) const SizedBox(height: 14),
            ],
          ),
        ),
      ],
    );
  }
}
