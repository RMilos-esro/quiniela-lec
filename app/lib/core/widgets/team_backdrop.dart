import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../features/teams/teams_data.dart';
import 'asset_image.dart';

/// Fondo con el color del equipo y su logo difuminado, que se desvanece
/// hacia abajo. Es fijo: el contenido se desplaza por encima.
class TeamBackdrop extends StatelessWidget {
  const TeamBackdrop({super.key, required this.team, required this.child});

  final Team team;
  final Widget child;

  static const _height = 400.0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: _height,
          child: IgnorePointer(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black, Colors.transparent],
              ).createShader(rect),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: team.color.withValues(alpha: 0.38),
                    ),
                  ),
                  Positioned(
                    top: 30,
                    right: -80,
                    width: 360,
                    height: 360,
                    child: Opacity(
                      opacity: 0.85,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                        child: AssetPic(team.logoAsset),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}
