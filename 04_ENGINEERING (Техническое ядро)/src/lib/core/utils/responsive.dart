import 'package:flutter/material.dart';

class Responsive {
  final BuildContext context;
  late double width;
  late double height;

  Responsive(this.context) {
    final size = MediaQuery.of(context).size;
    width = size.width;
    height = size.height;
  }

  bool get isSmallPhone => width < 360;
  bool get isStandardPhone => width >= 360 && width < 600;
  bool get isTabletOrWeb => width >= 600;

  double fontSize(double size) {
    if (isSmallPhone) return size * 0.88;
    if (isTabletOrWeb) return size * 1.15;
    return size;
  }

  double padding(double value) {
    if (isSmallPhone) return value * 0.75;
    return value;
  }

  int get gridCrossAxisCount {
    if (isTabletOrWeb) return 4;
    return 2;
  }

  double get gridAspectRatio {
    if (isSmallPhone) return 0.68;
    if (isTabletOrWeb) return 0.85;
    return 0.75;
  }
}
