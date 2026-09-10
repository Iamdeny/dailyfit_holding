import 'dart:async';

import 'package:flutter/foundation.dart';

enum DeliveryStatusStep {
  accepted('Заказ принят', '12:40'),
  assembling('Собираем на дарксторе', '12:42'),
  delivering('Курьер в пути', '12:48'),
  delivered('Заказ доставлен', '12:55');

  final String title;
  final String estimatedTime;
  const DeliveryStatusStep(this.title, this.estimatedTime);
}

class LiveTrackingService {
  bool _isActive = false;
  DeliveryStatusStep _currentStep = DeliveryStatusStep.accepted;
  Timer? _simulationTimer;

  bool get isActive => _isActive;
  DeliveryStatusStep get currentStep => _currentStep;

  // Запуск нативной Live Activity / Dynamic Island
  Future<void> startLiveActivity({required String orderId}) async {
    _isActive = true;
    _currentStep = DeliveryStatusStep.accepted;
    if (kDebugMode) {
      print('🚀 [LiveTracking] Started Live Activity for Order #$orderId');
    }

    // Симуляция смены статусов заказа в фоновом режиме каждые 8 секунд
    _startStatusSimulation();
  }

  void _startStatusSimulation() {
    _simulationTimer?.cancel();
    _simulationTimer = Timer.periodic(const Duration(seconds: 8), (timer) {
      if (_currentStep == DeliveryStatusStep.accepted) {
        updateStatus(DeliveryStatusStep.assembling);
      } else if (_currentStep == DeliveryStatusStep.assembling) {
        updateStatus(DeliveryStatusStep.delivering);
      } else if (_currentStep == DeliveryStatusStep.delivering) {
        updateStatus(DeliveryStatusStep.delivered);
        timer.cancel();
      }
    });
  }

  // Обновление состояния Live Activity (Dynamic Island / Lockscreen)
  Future<void> updateStatus(DeliveryStatusStep step) async {
    _currentStep = step;
    if (kDebugMode) {
      print('⚡ [LiveTracking] Updated status to: ${step.title}');
    }
  }

  // Завершение активности при доставке
  Future<void> stopLiveActivity() async {
    _isActive = false;
    _simulationTimer?.cancel();
    if (kDebugMode) {
      print('🛑 [LiveTracking] Live Activity stopped.');
    }
  }
}
