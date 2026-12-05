import 'dart:async';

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

/// Entrada rápida: aparece subiendo unos píxeles. Con "reducir movimiento"
/// activado en el sistema se muestra sin animar.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _t,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(_t),
        child: widget.child,
      ),
    );
  }
}
