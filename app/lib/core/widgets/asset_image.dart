import 'package:flutter/material.dart';

/// Muestra una imagen guardada en la base de datos como ruta relativa a
/// `assets/` (por ejemplo `equipos/G2/logo.png`).
class AssetPic extends StatelessWidget {
  const AssetPic(
    this.path, {
    super.key,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  final String? path;
  final BoxFit fit;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final p = path;
    if (p == null || p.isEmpty) return const _Missing();
    return Image.asset(
      'assets/$p',
      fit: fit,
      alignment: alignment,
      errorBuilder: (context, error, stackTrace) => const _Missing(),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: Theme.of(context).colorScheme.outline,
      ),
    );
  }
}
