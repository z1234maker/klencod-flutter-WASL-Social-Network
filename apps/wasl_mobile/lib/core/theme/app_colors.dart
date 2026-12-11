import 'package:flutter/material.dart';

/// WASL brand palette.
class AppColors {
  const AppColors._();

  static const violet = Color(0xFF6D28D9);
  static const cyan = Color(0xFF00C2FF);
  static const pink = Color(0xFFF02DB5);
  static const navy = Color(0xFF101225);
  static const white = Color(0xFFFFFFFF);

  static const brandGradient = LinearGradient(
    colors: [violet, cyan, pink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
