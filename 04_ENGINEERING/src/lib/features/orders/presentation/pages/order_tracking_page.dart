import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/services/live_tracking_service.dart';

class OrderTrackingPage extends StatefulWidget {
  const OrderTrackingPage({super.key});

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  final _liveService = getIt<LiveTrackingService>();

  @override
  void initState() {
    super.initState();
    // При открытии экрана трекинга автоматически активируем Live Activity / Dynamic Island
    if (!_liveService.isActive) {
      _liveService.startLiveActivity(orderId: '4082');
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentStep = _liveService.currentStep;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Заказ #4082',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.orangeAccent.shade100),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Colors.orangeAccent,
                      shape: BoxShape.circle,
                    ),
                    child:
                        const Icon(Icons.bolt, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Приедем через ~15 мин',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        currentStep.title,
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Статус доставки',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.sensors, size: 14, color: Colors.green),
                      SizedBox(width: 4),
                      Text(
                        'Live Island Active',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.green,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildStatusStep(
              DeliveryStatusStep.accepted.title,
              DeliveryStatusStep.accepted.estimatedTime,
              isCompleted: true,
            ),
            _buildStatusStep(
              DeliveryStatusStep.assembling.title,
              DeliveryStatusStep.assembling.estimatedTime,
              isCurrent: currentStep == DeliveryStatusStep.assembling,
              isCompleted:
                  currentStep.index > DeliveryStatusStep.assembling.index,
            ),
            _buildStatusStep(
              DeliveryStatusStep.delivering.title,
              DeliveryStatusStep.delivering.estimatedTime,
              isCurrent: currentStep == DeliveryStatusStep.delivering,
              isCompleted:
                  currentStep.index > DeliveryStatusStep.delivering.index,
            ),
            _buildStatusStep(
              DeliveryStatusStep.delivered.title,
              DeliveryStatusStep.delivered.estimatedTime,
              isCurrent: currentStep == DeliveryStatusStep.delivered,
              isLast: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusStep(
    String title,
    String time, {
    bool isCompleted = false,
    bool isCurrent = false,
    bool isLast = false,
  }) {
    final color =
        isCompleted || isCurrent ? Colors.orangeAccent : Colors.grey.shade300;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCurrent
                    ? Colors.orangeAccent
                    : (isCompleted ? Colors.orangeAccent : Colors.white),
                border: Border.all(color: color, width: 3),
              ),
              child: isCompleted
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 40,
                color: isCompleted ? Colors.orangeAccent : Colors.grey.shade300,
              ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: isCurrent || isCompleted
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: isCurrent || isCompleted ? Colors.black : Colors.grey,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(time,
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ],
    );
  }
}
