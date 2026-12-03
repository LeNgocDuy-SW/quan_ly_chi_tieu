import 'package:flutter/material.dart';

class AppColors {
  static Color background(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1E1E24)
        : const Color(0xFFF7F7F9);
  }

  static Color card(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF2C2C35)
        : Colors.white;
  }
  
  static Color cardElevated(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF383842)
        : const Color(0xFFF0F0F5);
  }

  static Color textPrimary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : Colors.black87;
  }

  static Color textSecondary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white54
        : Colors.black54;
  }
  
  static Color border(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white12
        : Colors.black12;
  }

  // Accent colors
  static const Color primaryPurple = Color(0xFFC7B9FF);
  static const Color primaryGreen = Color(0xFF8AE0AA);
  static const Color primaryYellow = Color(0xFFF9D876);
  static const Color primaryRed = Color(0xFFFFA2A2);
  static const Color headerPurple = Color(0xFFE5D9F2);
}
