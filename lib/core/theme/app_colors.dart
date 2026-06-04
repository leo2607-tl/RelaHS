import 'package:flutter/material.dart';

class AppColors {
  static const Color primaryBg = Color(0xFFF7F8FF);
  static const Color secondaryBg = Color(0xFFEEF2FF);
  static const Color tertiaryBg = Color(0xFFFDF4FF);

  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color elevatedCard = Color(0xFFF9FAFF);
  static const Color glass = Color(0xCCFFFFFF);

  static const Color primary = Color(0xFFA88BFF); 
  static const Color secondary = Color(0xFF52E5FF); 
  static const Color accentPink = Color(0xFFFF8FD8);
  static const Color accentMint = Color(0xFF7CF5C4);
  static const Color accentPeach = Color(0xFFFFB38A);

  static const Color textPrimary = Color(0xFF2B2E4A);
  static const Color textSecondary = Color(0xFF6D7396);
  static const Color textTertiary = Color(0xFF9AA3C7);

  static const Color border = Color(0xFFDDE3FF);
  static const Color divider = Color(0xFFE9EDFF);

  static const Color success = Color(0xFF42C98E);
  static const Color warning = Color(0xFFFFB454);
  static const Color error = Color(0xFFFF6B8A);
  static const Color info = Color(0xFF63B8FF);
  static const Color inactive = Color(0xFFB7BEDA);

  static const Color shadow = Color(0x140F1A4D);

  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF7F8FF),
      Color(0xFFF1F4FF),
      Color(0xFFFDF4FF),
    ],
  );

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFEDE7FF),
      Color(0xFFE9F8FF),
      Color(0xFFFFEEF8),
    ],
  );

  static const LinearGradient primaryGlowGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFA88BFF),
      Color(0xFF52E5FF),
    ],
  );

  static const LinearGradient pinkGlowGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFF8FD8),
      Color(0xFFA88BFF),
    ],
  );

  static const LinearGradient mintGlowGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF7CF5C4),
      Color(0xFF52E5FF),
    ],
  );
}