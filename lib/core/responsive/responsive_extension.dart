import 'package:flutter/material.dart';
import 'app_breakpoints.dart';

extension ResponsiveExtension on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;

  bool get isMobile => screenWidth < AppBreakpoints.mobile;

  bool get isTablet =>
      screenWidth >= AppBreakpoints.mobile &&
      screenWidth < AppBreakpoints.desktop;

  bool get isDesktop => screenWidth >= AppBreakpoints.desktop;

  double get horizontalPadding {
    if (isDesktop) return 32;
    if (isTablet) return 24;
    return 16;
  }

  double get contentMaxWidth {
    if (isDesktop) return 1400;
    if (isTablet) return 1000;
    return screenWidth;
  }

  int get branchGridCount {
    if (isDesktop) return 4;
    if (isTablet) return 3;
    return 2;
  }
}