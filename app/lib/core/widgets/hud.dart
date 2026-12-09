import 'package:flutter/material.dart';

/// Barra inclinada, el "slash" que se repite en titulares y secciones.
class _Slash extends StatelessWidget {
  const _Slash({this.height = 14});

  final double height;

  @override
  Widget build(BuildContext context) => Transform(
    transform: Matrix4.skewX(-0.4),
    child: Container(
      width: 6,
      height: height,
      color: Theme.of(context).colorScheme.primary,
    ),
  );
}

/// Titular grande de pantalla: etiqueta pequeña encima y título en display.
class ScreenHeadline extends StatelessWidget {
  const ScreenHeadline({super.key, required this.kicker, required this.title});

  final String kicker;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _Slash(),
              const SizedBox(width: 8),
              Text(
                kicker.toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          Text(
            title.toUpperCase(),
            style: theme.textTheme.displayMedium?.copyWith(height: 1.05),
          ),
        ],
      ),
    );
  }
}

/// Título de sección: slash, texto en mayúsculas y una línea que se alarga.
class HudTitle extends StatelessWidget {
  const HudTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Row(
        children: [
          const _Slash(),
          const SizedBox(width: 8),
          Text(
            text.toUpperCase(),
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Divider(height: 1)),
        ],
      ),
    );
  }
}

/// Esquinas de mira en arriba-izquierda y abajo-derecha (las otras dos las
/// ocupa el corte de las tarjetas). Se dibuja encima y no bloquea toques.
class HudCorners extends StatelessWidget {
  const HudCorners({super.key, required this.child, this.length = 14});

  final Widget child;
  final double length;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _CornerPainter(
      Theme.of(context).colorScheme.primary,
      length,
    ),
    child: child,
  );
}

class _CornerPainter extends CustomPainter {
  _CornerPainter(this.color, this.len);

  final Color color;
  final double len;

  // La Card tiene 4 px de margen: se dibuja 2 px por fuera de su borde.
  static const _inset = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square;
    const l = _inset;
    final r = size.width - _inset;
    final b = size.height - _inset;
    canvas.drawPath(
      Path()
        ..moveTo(l, l + len)
        ..lineTo(l, l)
        ..lineTo(l + len, l),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(r, b - len)
        ..lineTo(r, b)
        ..lineTo(r - len, b),
      p,
    );
  }

  @override
  bool shouldRepaint(_CornerPainter old) =>
      old.color != color || old.len != len;
}

/// Antes animaba la entrada; ahora solo devuelve el hijo. Se mantiene para
/// no tocar los sitios donde se usa.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) => child;
}

/// Avatar con la inicial del nombre y un color estable generado a partir de él.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hue =
        (name.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0xFFFF) % 360)
            .toDouble();
    final color = HSLColor.fromAHSL(1, hue, 0.6, 0.55).toColor();
    final t = name.trim();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.22),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Text(
        t.isEmpty ? '?' : t[0].toUpperCase(),
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
