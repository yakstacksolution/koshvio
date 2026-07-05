import 'package:flutter/material.dart';

/// Font sizes used by [KoshvioTextTheme].
class AppFontSizes {
  AppFontSizes._();

  static const double bodyMiniSubTitle = 10;
  static const double bodyTextSmall = 12;
  static const double bodySubTitle = 13;
  static const double bodyTextMedium = 14;
  static const double bodyTextLarge = 16;
  static const double headingSubTitle = 16;
  static const double headingXSmall = 18;
  static const double headingSmall = 20;
  static const double headingMedium = 24;
  static const double headingLarge = 28;
}

class KoshvioTextTheme {
  TextStyle? bodyMiniSubTitle;
  TextStyle? bodySubTitle;
  TextStyle? bodyTextSmall;
  TextStyle? bodyTextMedium;
  TextStyle? bodyTextLarge;
  TextStyle? headingSubTitle;
  TextStyle? headingSmall;
  TextStyle? headingXSmall;
  TextStyle? headingMedium;
  TextStyle? headingLarge;

  KoshvioTextTheme({
    this.bodyMiniSubTitle,
    this.bodySubTitle,
    this.bodyTextSmall,
    this.bodyTextMedium,
    this.bodyTextLarge,
    this.headingSubTitle,
    this.headingSmall,
    this.headingXSmall,
    this.headingMedium,
    this.headingLarge,
  });
}
