import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';

class SecureappsTheme {
  static ThemeData light() => FlexThemeData.light(
        scheme: FlexScheme.deepPurple,
        useMaterial3: true,
        subThemesData: const FlexSubThemesData(
          defaultRadius: 10,
          inputDecoratorRadius: 8,
        ),
        visualDensity: VisualDensity.standard,
      );

  static ThemeData dark() => FlexThemeData.dark(
        scheme: FlexScheme.deepPurple,
        useMaterial3: true,
        subThemesData: const FlexSubThemesData(
          defaultRadius: 10,
          inputDecoratorRadius: 8,
        ),
        visualDensity: VisualDensity.standard,
      );
}

