import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppDecoration {
  AppDecoration._();

  static final BorderRadius radius12 = BorderRadius.circular(12);
  static final BorderRadius radius16 = BorderRadius.circular(16);
  static final BorderRadius radius18 = BorderRadius.circular(18);
  static final BorderRadius radius20 = BorderRadius.circular(20);
  static final BorderRadius radius24 = BorderRadius.circular(24);
  static final BorderRadius radius28 = BorderRadius.circular(28);
  static final BorderRadius radius32 = BorderRadius.circular(32);

  static const LinearGradient primaryGradient = AppColors.primaryGlowGradient;
  static const LinearGradient pinkGradient = AppColors.pinkGlowGradient;
  static const LinearGradient mintGradient = AppColors.mintGlowGradient;
  static const LinearGradient pageGradient = AppColors.pageGradient;
  static const LinearGradient heroGradient = AppColors.heroGradient;

  static List<BoxShadow> softCardShadow = [
    BoxShadow(
      color: AppColors.shadow.withOpacity(0.10),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
    BoxShadow(
      color: Colors.white.withOpacity(0.75),
      blurRadius: 10,
      offset: const Offset(-3, -3),
    ),
  ];

  static List<BoxShadow> glowShadow = [
    BoxShadow(
      color: AppColors.primary.withOpacity(0.24),
      blurRadius: 20,
      spreadRadius: 1,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> cyanGlowShadow = [
    BoxShadow(
      color: AppColors.secondary.withOpacity(0.26),
      blurRadius: 22,
      spreadRadius: 1,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> pinkGlowShadow = [
    BoxShadow(
      color: AppColors.accentPink.withOpacity(0.24),
      blurRadius: 22,
      spreadRadius: 1,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> mintGlowShadow = [
    BoxShadow(
      color: AppColors.accentMint.withOpacity(0.24),
      blurRadius: 22,
      spreadRadius: 1,
      offset: const Offset(0, 8),
    ),
  ];

  static BoxDecoration glassCard({
    BorderRadius? borderRadius,
    Gradient? gradient,
    List<BoxShadow>? boxShadow,
    double opacity = 0.58,
  }) {
    return BoxDecoration(
      borderRadius: borderRadius ?? radius24,
      border: Border.all(
        color: Colors.white.withOpacity(0.72),
        width: 1.2,
      ),
      gradient: gradient ??
          LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(opacity),
              AppColors.elevatedCard.withOpacity(0.92),
            ],
          ),
      boxShadow: boxShadow ?? softCardShadow,
    );
  }

  static BoxDecoration neonCard({
    BorderRadius? borderRadius,
    Gradient? gradient,
    List<BoxShadow>? boxShadow,
  }) {
    return BoxDecoration(
      borderRadius: borderRadius ?? radius24,
      border: Border.all(
        color: Colors.white.withOpacity(0.85),
        width: 1.1,
      ),
      gradient: gradient ??
          LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: const [
              Color(0xFFFFFFFF),
              Color(0xFFF9FAFF),
            ],
          ),
      boxShadow: boxShadow ?? softCardShadow,
    );
  }

  static BoxDecoration orbDecoration({
    Gradient? gradient,
    List<BoxShadow>? boxShadow,
  }) {
    return BoxDecoration(
      shape: BoxShape.circle,
      gradient: gradient ?? primaryGradient,
      boxShadow: boxShadow ?? glowShadow,
    );
  }
}