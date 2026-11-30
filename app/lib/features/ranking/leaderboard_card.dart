import 'package:flutter/material.dart';

import '../leagues/leagues_data.dart';

/// Tabla de clasificacion (de una liga o global). Resalta mi fila.
class LeaderboardCard extends StatelessWidget {
  const LeaderboardCard({super.key, required this.rows, required this.meId});

  final List<LeaderRow> rows;
  final String? meId;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Aún no hay clasificación.'),
        ),
      );
    }
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final r in rows)
            ListTile(
              selected: r.userId == meId,
              leading: SizedBox(
                width: 40,
                child: Text(
                  '#${r.rank}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              title: Text(r.userId == meId ? '${r.username} (tú)' : r.username),
              subtitle: Text('${r.hits} aciertos · ${r.exacts} marcadores exactos'),
              trailing: Text('${r.points}', style: theme.textTheme.titleLarge),
            ),
        ],
      ),
    );
  }
}
