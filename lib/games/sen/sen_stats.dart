import '../../stats/game_record.dart';
import '../../stats/stats_calculator.dart';
import 'sen_game.dart';

/// Sen awards (from the finished game, which knows who said "Wake up!") and
/// records (from the saved games).
class SenStats {
  static const int nightmareThreshold = 20;

  static String _join(Iterable<String> names) => names.join(' & ');

  static String _times(int n) => n > 1 ? ' ($n×)' : '';

  static List<Award> awards(SenGame game) {
    final result = <Award>[];
    final names = {for (final p in game.players) p.id: p.name};

    void most(String emoji, String title, String explanation, WakeUpResult kind) {
      final counts = <String, int>{};
      for (final r in game.rounds) {
        if (r.wakeUpResult == kind) counts.update(r.wakeUp!, (v) => v + 1, ifAbsent: () => 1);
      }
      if (counts.isEmpty) return;
      final top = counts.values.reduce((a, b) => a > b ? a : b);
      final who = counts.entries.where((e) => e.value == top).map((e) => names[e.key]!);
      result.add(Award(emoji, title, '${_join(who)}${_times(top)}', explanation));
    }

    most('⏰', 'Early Bird', 'Most successful "Wake up!" calls', WakeUpResult.success);
    most('😱', 'Rude Awakening', 'Most "Wake up!" calls that backfired', WakeUpResult.penalty);

    // Nightmare: the most ravens scored in one round.
    var worst = 0;
    final worstIds = <String>{};
    for (final r in game.rounds) {
      for (final e in r.scores.entries) {
        if (e.value > worst) {
          worst = e.value;
          worstIds.clear();
        }
        if (e.value == worst) worstIds.add(e.key);
      }
    }
    if (worst >= nightmareThreshold) {
      result.add(Award('🐦‍⬛', 'Nightmare', '${_join(worstIds.map((id) => names[id]!))} ($worst)',
          'Most ravens in a single round'));
    }

    // Comeback: a winner who was alone in last place after round 2 or later.
    final comeback = <String>[];
    for (final w in game.winners) {
      var total = {for (final p in game.players) p.id: 0};
      for (var i = 0; i < game.rounds.length; i++) {
        final scores = game.rounds[i].scores;
        total = {for (final e in total.entries) e.key: e.value + (scores[e.key] ?? 0)};
        if (i == 0) continue;
        final maxTotal = total.values.reduce((a, b) => a > b ? a : b);
        final last = total.entries.where((e) => e.value == maxTotal).toList();
        if (last.length == 1 && last.first.key == w.id) {
          comeback.add(w.name);
          break;
        }
      }
    }
    if (comeback.isNotEmpty) result.add(Award('🚀', 'Comeback', _join(comeback), 'Won after being last'));

    return result;
  }

  static List<RecordLine> recordLines(List<GameRecord> games) {
    RecordLine? best(String title, int? Function(GameRecord g, PlayerResult p) value,
        {required bool lower, bool winnersOnly = false, String Function(int v)? format}) {
      int? top;
      final names = <String>{};
      for (final g in games) {
        for (final p in winnersOnly ? g.winners : g.finishers) {
          final v = value(g, p);
          if (v == null) continue;
          if (top == null || (lower ? v < top : v > top)) {
            top = v;
            names.clear();
          }
          if (v == top) names.add(p.name);
        }
      }
      if (top == null) return null;
      return RecordLine(title, '${format?.call(top) ?? top} · ${_join(names)}');
    }

    final longest = games.isEmpty ? 0 : games.map((g) => g.rounds).reduce((a, b) => a > b ? a : b);
    final zeros = best('😴 Most rounds on 0 in a game', (g, p) {
      final n = p.scores.where((s) => s == 0).length;
      return n == 0 ? null : n;
    }, lower: false);
    return [
      best('🎯 Lowest winning score', (g, p) => p.total, lower: true, winnersOnly: true),
      if (longest > 0) RecordLine('⏳ Longest game', '$longest rounds'),
      best('💥 Worst single round', (g, p) => p.scores.isEmpty ? null : p.scores.reduce((a, b) => a > b ? a : b),
          lower: false),
      zeros,
    ].whereType<RecordLine>().toList();
  }
}
