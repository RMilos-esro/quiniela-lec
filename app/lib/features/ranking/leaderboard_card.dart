import 'package:flutter/material.dart';

import '../../core/widgets/hud.dart';
import '../leagues/leagues_data.dart';

/// Clasificación (de una liga o global): podio con los 3 primeros y lista con
/// el resto. Resalta mi fila.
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
    final podium = rows.length >= 3 && rows.first.points > 0;
    final rest = podium ? rows.skip(3).toList() : rows;

    return Column(
      children: [
        if (podium) _Podium(rows: rows, meId: meId),
        if (rest.isNotEmpty)
          Card(
            child: Column(
              children: [
                for (final r in rest)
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
                    title: Text(
                      r.userId == meId ? '${r.username} (tú)' : r.username,
                    ),
                    subtitle: Text(
                      '${r.hits} aciertos · ${r.exacts} marcadores exactos',
                    ),
                    trailing: Text(
                      '${r.points}',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.rows, required this.meId});

  final List<LeaderRow> rows;
  final String? meId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // El 1.º va en el centro y el más alto.
          for (final i in const [1, 0, 2])
            Expanded(
              child: _PodiumSlot(
                row: rows[i],
                place: i,
                isMe: rows[i].userId == meId,
              ),
            ),
        ],
      ),
    );
  }
}

class _PodiumSlot extends StatelessWidget {
  const _PodiumSlot({
    required this.row,
    required this.place,
    required this.isMe,
  });

  final LeaderRow row;
  final int place; // 0, 1 o 2
  final bool isMe;

  static const _colors = [
    Color(0xFFFFC53D), // oro
    Color(0xFFC0C7D1), // plata
    Color(0xFFCD7F32), // bronce
  ];
  static const _heights = [96.0, 72.0, 56.0];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _colors[place];
    return Column(
      children: [
        InitialsAvatar(row.username, size: place == 0 ? 56 : 46),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            isMe ? '${row.username} (tú)' : row.username,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
        ),
        Text(
          '${row.points} pts',
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: _heights[place],
          margin: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.35),
                color.withValues(alpha: 0.04),
              ],
            ),
            border: Border(
              top: BorderSide(
                color: isMe ? theme.colorScheme.primary : color,
                width: 3,
              ),
            ),
          ),
          child: Text(
            '${row.rank}',
            style: theme.textTheme.displaySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
