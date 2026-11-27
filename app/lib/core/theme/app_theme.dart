import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const _seed = Color(
    0xFF00B4B4,
  ); // turquesa, a juego con el logo de la LEC

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: _seed),
  );

  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.dark,
    ),
  );
}
