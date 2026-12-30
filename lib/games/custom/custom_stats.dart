import '../../stats/game_record.dart';
import '../../stats/stats_calculator.dart';
import '../game_type.dart';

/// Records of a custom game, worked out from the scores alone.
class CustomStats {
  static List<RecordLine> recordLines(GameType game, List<GameRecord> games) {
    final rules = game.rules;
    if (rules == null) return [];
    final lowest = game.lowestWins;

    /// The best value of [value] over all finishers, with who reached it.
    /// [better] decides; values that are null are skipped.
    RecordLine? best(String title, int? Function(GameRecord g, PlayerResult p) value,
        {required bool Function(int a, int b) better, bool winnersOnly = false, String suffix = ''}) {
      int? top;
      final names = <String>{};
      for (final g in games) {
        for (final p in winnersOnly ? g.winners : g.finishers) {
          final v = value(g, p);
          if (v == null) continue;
          if (top == null || better(v, top)) {
            top = v;
            names.clear();
          }
          if (v == top) names.add(p.name);
        }
      }
      return top == null ? null : RecordLine(title, '$top$suffix · ${names.join(' & ')}');
    }

    bool higher(int a, int b) => a > b;
    bool lower(int a, int b) => a < b;
    final winning = lowest ? lower : higher;

    if (rules.mode == ScoringMode.rounds) {
      int? bestRound(PlayerResult p) =>
          p.scores.isEmpty ? null : p.scores.reduce((a, b) => winning(a, b) ? a : b);
      final longest = games.isEmpty ? 0 : games.map((g) => g.rounds).reduce((a, b) => a > b ? a : b);
      return [
        best('🏆 Best winning score', (g, p) => p.total, better: winning, winnersOnly: true),
        best('⭐ Best round', (g, p) => bestRound(p), better: winning),
        if (longest > 0) RecordLine('⏱️ Longest game', '$longest rounds'),
      ].whereType<RecordLine>().toList();
    }

    // Categories are matched by name, so renaming one starts a new record.
    int? category(GameRecord g, PlayerResult p, String name) {
      final i = g.categories?.indexOf(name) ?? -1;
      return i == -1 || i >= p.scores.length ? null : p.scores[i];
    }

    return [
      best(lowest ? '🏆 Lowest score' : '🏆 Highest score', (g, p) => p.total, better: winning),
      for (final c in rules.categories)
        c.negative
            ? best('⭐ Least lost to ${c.name}', (g, p) => category(g, p, c.name), better: higher)
            : best('⭐ Most points from ${c.name}', (g, p) => category(g, p, c.name), better: higher),
    ].whereType<RecordLine>().toList();
  }
}
