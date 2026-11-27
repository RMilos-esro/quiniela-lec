import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Pantalla provisional de cada pestana; se ira sustituyendo fase a fase.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Perfil',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push('/perfil'),
          ),
        ],
      ),
      body: Center(child: Text('$title · próximamente')),
    );
  }
}
