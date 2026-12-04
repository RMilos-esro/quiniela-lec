import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import 'team.dart';

export 'team.dart';

const roleOrder = ['TOP', 'JUNGLE', 'MID', 'ADC', 'SUPPORT'];

const _fallbackColor = Color(0xFF3A4660);

Color _parseColor(String? hex) {
  final v = (hex != null && hex.length == 7)
      ? int.tryParse(hex.substring(1), radix: 16)
      : null;
  return v == null ? _fallbackColor : Color(0xFF000000 | v);
}

class SeasonSplit {
  const SeasonSplit({
    required this.id,
    required this.name,
    required this.startsAt,
  });

  final String id;
  final String name;
  final DateTime startsAt;
}

/// No hay ningun split en la base de datos.
class NoSplitException implements Exception {
  const NoSplitException();

  @override
  String toString() => 'No hay ningun split configurado en la base de datos.';
}

class RosterEntry {
  const RosterEntry({
    required this.team,
    required this.playerId,
    required this.nickname,
    required this.imageAsset,
    required this.role,
    required this.isStarter,
  });

  final Team team;
  final String playerId;
  final String nickname;
  final String? imageAsset;
  final String role;
  final bool isStarter;
}

/// El split activo: el marcado con `is_current` (ver 14_split_and_profiles.sql).
/// Si ninguno lo esta, el de inicio mas reciente. Asi, insertar el siguiente
/// split en la base de datos no cambia nada hasta que se active a proposito.
final currentSplitProvider = FutureProvider<SeasonSplit>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client
      .from('splits')
      .select('id, name, starts_at')
      .order('is_current', ascending: false)
      .order('starts_at', ascending: false)
      .limit(1);
  if (rows.isEmpty) throw const NoSplitException();
  final row = rows.first;
  return SeasonSplit(
    id: row['id'] as String,
    name: row['name'] as String,
    startsAt: DateTime.parse(row['starts_at'] as String),
  );
});

/// Todas las plantillas del split actual, en una sola consulta.
final rostersProvider = FutureProvider<List<RosterEntry>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final split = await ref.watch(currentSplitProvider.future);

  final rows = await client
      .from('rosters')
      .select(
        'role, is_starter, players(id, nickname, image_asset), '
        'teams(id, name, short_name, logo_asset, color)',
      )
      .eq('split_id', split.id);

  return [
    for (final r in rows)
      RosterEntry(
        role: r['role'] as String,
        isStarter: r['is_starter'] as bool,
        playerId: (r['players'] as Map<String, dynamic>)['id'] as String,
        nickname: (r['players'] as Map<String, dynamic>)['nickname'] as String,
        imageAsset:
            (r['players'] as Map<String, dynamic>)['image_asset'] as String?,
        team: Team.fromJson(r['teams'] as Map<String, dynamic>),
      ),
  ];
});

/// Equipos del split, ordenados por nombre.
final teamsProvider = Provider<AsyncValue<List<Team>>>((ref) {
  return ref.watch(rostersProvider).whenData((entries) {
    final byId = <String, Team>{for (final e in entries) e.team.id: e.team};
    return byId.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  });
});

/// Plantilla de un equipo: titulares primero y por orden de rol.
List<RosterEntry> rosterOf(List<RosterEntry> all, String teamId) {
  final list = all.where((e) => e.team.id == teamId).toList();
  list.sort((a, b) {
    final byStarter = (b.isStarter ? 1 : 0).compareTo(a.isStarter ? 1 : 0);
    if (byStarter != 0) return byStarter;
    return roleOrder.indexOf(a.role).compareTo(roleOrder.indexOf(b.role));
  });
  return list;
}
