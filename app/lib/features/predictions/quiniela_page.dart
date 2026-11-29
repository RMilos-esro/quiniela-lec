import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/date_format.dart';
import '../../core/widgets/profile_action.dart';
import '../preseason/preseason_data.dart';
import '../teams/teams_data.dart';

/// Pestana Quiniela. De momento solo la pretemporada; en la Fase 6 se
/// anadiran aqui las series por jornada.
class QuinielaPage extends ConsumerWidget {
  const QuinielaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final split = ref.watch(currentSplitProvider);
    final picks = ref.watch(preseasonProvider);

    final subtitle = split.when(
      data: (s) => 'Cierra el ${formatDateTimeEs(s.startsAt)}',
      loading: () => 'Cargando…',
      error: (error, stack) => 'No se pudo cargar',
    );
    final saved = picks.when(
      data: (p) => p != null,
      loading: () => false,
      error: (error, stack) => false,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiniela'),
        actions: const [ProfileAction()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.emoji_events),
              title: const Text('Pretemporada'),
              subtitle: Text('Campeón y 6 equipos de playoffs\n$subtitle'),
              isThreeLine: true,
              trailing: Chip(label: Text(saved ? 'Guardada' : 'Pendiente')),
              onTap: () => context.go('/quiniela/pretemporada'),
            ),
          ),
        ],
      ),
    );
  }
}
