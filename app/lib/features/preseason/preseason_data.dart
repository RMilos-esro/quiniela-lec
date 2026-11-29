import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import '../auth/auth_providers.dart';
import '../teams/teams_data.dart';

class PreseasonPicks {
  const PreseasonPicks({required this.championId, required this.playoffIds});

  final String championId;
  final Set<String> playoffIds;
}

/// Elecciones guardadas del usuario actual en el split actual (o null).
final preseasonProvider = FutureProvider<PreseasonPicks?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final split = await ref.watch(currentSplitProvider.future);
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) return null;

  final row = await client
      .from('preseason_picks')
      .select('champion_team_id, playoff_team_ids')
      .eq('split_id', split.id)
      .eq('user_id', uid)
      .maybeSingle();
  if (row == null) return null;

  return PreseasonPicks(
    championId: row['champion_team_id'] as String,
    playoffIds: {
      for (final id in row['playoff_team_ids'] as List<dynamic>) id as String,
    },
  );
});
