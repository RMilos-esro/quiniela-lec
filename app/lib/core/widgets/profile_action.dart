import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Boton de perfil para la barra superior.
class ProfileAction extends StatelessWidget {
  const ProfileAction({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Perfil',
      icon: const Icon(Icons.account_circle_outlined),
      onPressed: () => context.push('/perfil'),
    );
  }
}
