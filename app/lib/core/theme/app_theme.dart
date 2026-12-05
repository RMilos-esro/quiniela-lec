import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colores de estado, los mismos en toda la app.
abstract final class AppColors {
  static const hit = Color(0xFF2ECC71); // acierto
  static const miss = Color(0xFF8A94A6); // fallo / sin dato
  static const warn = Color(0xFFFFB020); // cierra pronto
  static const live = Color(0xFFFF4D4D); // en juego
}

abstract final class AppTheme {
  static const _accent = Color(0xFF14E0D0);
  static const _bg = Color(0xFF0B0F17);
  static const _radius = BorderRadius.all(Radius.circular(6));

  /// Rectángulo con dos esquinas cortadas (arriba-derecha y abajo-izquierda).
  static BeveledRectangleBorder cut(
    double r, {
    BorderSide side = BorderSide.none,
  }) => BeveledRectangleBorder(
    borderRadius: BorderRadius.only(
      topRight: Radius.circular(r),
      bottomLeft: Radius.circular(r),
    ),
    side: side,
  );

  static final ThemeData dark = _build();

  static ThemeData _build() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: _accent,
          onPrimary: _bg,
          surface: _bg,
          surfaceContainerLowest: _bg,
          surfaceContainerLow: const Color(0xFF0F1521),
          surfaceContainer: const Color(0xFF131A29),
          surfaceContainerHigh: const Color(0xFF182033),
          surfaceContainerHighest: const Color(0xFF1F2940),
          outline: const Color(0xFF3A4660),
          outlineVariant: const Color(0xFF232C40),
        );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final body = GoogleFonts.barlowTextTheme(base.textTheme);

    TextStyle? display(TextStyle? s) => GoogleFonts.barlowCondensed(
      textStyle: s,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final text = body.copyWith(
      displayLarge: display(body.displayLarge),
      displayMedium: display(body.displayMedium),
      displaySmall: display(body.displaySmall),
      headlineLarge: display(body.headlineLarge),
      headlineMedium: display(body.headlineMedium),
      headlineSmall: display(body.headlineSmall),
      titleLarge: display(body.titleLarge),
      titleMedium: display(body.titleMedium),
    );

    final buttonText = display(text.titleMedium?.copyWith(fontSize: 16));
    final buttonShape = cut(8);

    return base.copyWith(
      scaffoldBackgroundColor: _bg,
      textTheme: text,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final p in TargetPlatform.values) p: const _KineticTransitions(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: _bg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: text.headlineSmall?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: cut(14, side: BorderSide(color: scheme.outlineVariant)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: _radius),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          textStyle: buttonText,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: _radius),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        indicatorColor: _accent.withValues(alpha: 0.18),
        indicatorShape: RoundedRectangleBorder(borderRadius: _radius),
        labelTextStyle: WidgetStatePropertyAll(
          display(text.labelMedium?.copyWith(fontSize: 13)),
        ),
      ),
    );
  }
}

/// Entrada lateral corta con fundido (200-300 ms). Sin animar si el sistema
/// pide reducir movimiento.
class _KineticTransitions extends PageTransitionsBuilder {
  const _KineticTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: curved.drive(
          Tween(begin: const Offset(0.05, 0), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }
}
