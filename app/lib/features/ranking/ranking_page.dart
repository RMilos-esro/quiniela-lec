import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/hud.dart';
import '../../core/widgets/profile_action.dart';
import '../leagues/leagues_data.dart';
import 'leaderboard_card.dart';

/// Ranking global de todos los usuarios del split actual.
class RankingPage extends ConsumerWidget {
  const RankingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(globalLeaderboardProvider);
    final mine = ref
        .watch(myGlobalRankProvider)
        .when(
          data: (r) => r,
          loading: () => null,
          error: (error, stack) => null,
        );
    final me = supabase.auth.currentUser?.id;

    return Scaffold(
      appBar: AppBar(actions: const [ProfileAction()]),
      body: board.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'No se pudo cargar el ranking.',
          onRetry: () => retryFromSplit(ref),
        ),
        data: (rows) => Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(globalLeaderboardProvider);
                  ref.invalidate(myGlobalRankProvider);
                  await ref.read(globalLeaderboardProvider.future);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    const ScreenHeadline(
                      kicker: 'LEC · $kSeasonLabel',
                      title: 'Ranking',
                    ),
                    const SizedBox(height: 8),
                    LeaderboardCard(rows: rows, meId: me),
                    if (mine != null && mine.total > rows.length)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Se muestran los ${rows.length} primeros.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (mine != null)
              Card(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ListTile(
                  leading: const Icon(Icons.leaderboard),
                  title: Text('Tu posición: #${mine.rank} de ${mine.total}'),
                  trailing: Text(
                    '${mine.points} pts',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
