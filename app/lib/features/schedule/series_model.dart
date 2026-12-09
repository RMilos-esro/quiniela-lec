class Series {
  const Series({
    required this.id,
    required this.stage,
    required this.roundLabel,
    required this.bestOf,
    required this.scheduledAt,
    required this.status,
    required this.teamAId,
    required this.teamBId,
    required this.scoreA,
    required this.scoreB,
  });

  factory Series.fromJson(Map<String, dynamic> j) => Series(
    id: j['id'] as String,
    stage: j['stage'] as String,
    roundLabel: j['round_label'] as String?,
    bestOf: (j['best_of'] as num).toInt(),
    scheduledAt: DateTime.parse(j['scheduled_at'] as String),
    status: j['status'] as String,
    teamAId: j['team_a_id'] as String?,
    teamBId: j['team_b_id'] as String?,
    scoreA: (j['score_a'] as num?)?.toInt(),
    scoreB: (j['score_b'] as num?)?.toInt(),
  );

  final String id;
  final String stage;
  final String? roundLabel;
  final int bestOf;
  final DateTime scheduledAt;
  final String status;
  final String? teamAId;
  final String? teamBId;
  final int? scoreA;
  final int? scoreB;

  bool get isFinished => status == 'finished';
  bool get isPlayoffs => stage == 'playoffs';

  /// Victorias necesarias para ganar: 2 en Bo3, 3 en Bo5.
  int get winsNeeded => bestOf ~/ 2 + 1;
}

/// Hora de cierre de cada serie, por id. Liga regular: el primer partido de su
/// jornada (round_label). Playoffs o sin jornada: su propia hora. Debe
/// coincidir con series_lock_at en SQL (16_weekly_lock.sql).
Map<String, DateTime> computeSeriesLocks(List<Series> all) {
  final first = <String, DateTime>{};
  for (final s in all) {
    final r = s.roundLabel;
    if (s.isPlayoffs || r == null) continue;
    final cur = first[r];
    if (cur == null || s.scheduledAt.isBefore(cur)) first[r] = s.scheduledAt;
  }
  return {
    for (final s in all)
      s.id: (s.isPlayoffs ? null : first[s.roundLabel]) ?? s.scheduledAt,
  };
}
