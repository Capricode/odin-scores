import '../../models/player.dart';
import '../../stats/game_record.dart';
import '../game_type.dart';

/// A custom game being played: the scores entered so far. Used by both the
/// round-based and the count-at-the-end screen, and saved as-is so the game
/// survives an app crash. It keeps its own copy of [game], so editing or
/// deleting the game type doesn't affect a game in progress.
class CustomGame {
  final GameType game;
  final List<Player> players;

  /// Scores by player id. Rounds mode: one entry per finished round.
  /// Categories mode: one entry per category, null until entered.
  final Map<String, List<int?>> scores;

  /// Values entered to break a tie for first place, by player id.
  final Map<String, int> tieBreakValues;

  /// Rounds mode: the points of the round being entered, by player id.
  final Map<String, int?> pending;

  bool finished;

  /// When the game was finished; identifies its record in the statistics so
  /// a correction replaces it.
  DateTime? finishedAt;

  CustomGame(this.game, List<Player> players)
      : players = List.of(players),
        scores = {
          for (final p in players)
            p.id: game.rules!.mode == ScoringMode.categories
                ? List<int?>.filled(game.rules!.categories.length, null)
                : <int?>[],
        },
        tieBreakValues = {},
        pending = {for (final p in players) p.id: null},
        finished = false;

  CustomGame._(
    this.game,
    this.players,
    this.scores,
    this.tieBreakValues,
    this.pending,
    this.finished,
    this.finishedAt,
  );

  CustomRules get rules => game.rules!;

  bool get isRounds => rules.mode == ScoringMode.rounds;

  int total(String playerId) => scores[playerId]!.fold(0, (sum, s) => sum + (s ?? 0));

  // ---------------------------------------------------------------- rounds

  int get roundCount => players.isEmpty ? 0 : scores[players.first.id]!.length;

  void addRound(Map<String, int> round) {
    for (final p in players) {
      scores[p.id]!.add(round[p.id] ?? 0);
    }
  }

  /// True when every player has points for the round being entered.
  bool get pendingComplete => pending.values.every((v) => v != null);

  /// True when some points of the round being entered are there.
  bool get hasPending => pending.values.any((v) => v != null);

  /// Adds the round being entered and starts the next one.
  void commitRound() {
    addRound({for (final e in pending.entries) e.key: e.value ?? 0});
    clearPending();
  }

  void clearPending() => pending.updateAll((id, v) => null);

  /// Takes the last round back into [pending], so it can be corrected.
  void undoRound() {
    if (roundCount == 0) return;
    for (final p in players) {
      pending[p.id] = scores[p.id]!.removeLast();
    }
  }

  /// True when the end rule says the game is over.
  bool get endReached {
    if (!isRounds || roundCount == 0) return false;
    return switch (rules.endRule) {
      EndRule.manual => false,
      EndRule.targetScore => players.any((p) => total(p.id) >= rules.endValue),
      EndRule.fixedRounds => roundCount >= rules.endValue,
    };
  }

  // ------------------------------------------------------------ categories

  /// True when every score is entered (always true for rounds).
  bool get complete => scores.values.every((s) => s.every((v) => v != null));

  /// Number of players whose scores are all entered.
  int get playersComplete => players.where((p) => scores[p.id]!.every((v) => v != null)).length;

  // --------------------------------------------------------------- results

  void setScore(String playerId, int row, int? value) => scores[playerId]![row] = value;

  /// Players with the best total, before any tiebreak.
  List<Player> get leaders {
    if (players.isEmpty) return [];
    final best = players.map((p) => total(p.id)).reduce((a, b) => game.beats(a, b) ? a : b);
    return players.where((p) => total(p.id) == best).toList();
  }

  /// Tied leaders that still have to enter a tiebreak value.
  List<Player> get missingTieBreakValues {
    if (rules.tieBreaker.kind != TieBreakKind.value) return [];
    final l = leaders;
    if (l.length < 2) return [];
    return l.where((p) => !tieBreakValues.containsKey(p.id)).toList();
  }

  int? _tieBreak(Player p, Set<String> leaderIds) {
    final tb = rules.tieBreaker;
    switch (tb.kind) {
      case TieBreakKind.shared:
        return null;
      case TieBreakKind.value:
        return leaderIds.contains(p.id) ? tieBreakValues[p.id] : null;
      case TieBreakKind.category:
        final i = rules.categories.indexWhere((c) => c.id == tb.categoryId);
        if (i == -1) return null;
        final v = scores[p.id]![i] ?? 0;
        // Points of a category that counts negative are compared as entered.
        return rules.categories[i].negative ? -v : v;
    }
  }

  GameRecord record() {
    final leaderIds = leaders.length > 1 ? leaders.map((p) => p.id).toSet() : <String>{};
    return GameRecord(
      game: game,
      // A record made before the game is finished is only used for ranking.
      playedAt: finishedAt ?? DateTime.now(),
      lowestWins: game.lowestWins,
      tieBreakHighestWins: rules.tieBreaker.highestWins,
      categories: isRounds ? null : [for (final c in rules.categories) c.name],
      players: [
        for (final p in players)
          PlayerResult(
            name: p.name,
            scores: [for (final s in scores[p.id]!) s ?? 0],
            tieBreak: _tieBreak(p, leaderIds),
          ),
      ],
    );
  }

  /// Winners after the tiebreak; several when the tie isn't broken.
  List<Player> get winners {
    final r = record();
    final w = r.winners.toSet();
    return [
      for (var i = 0; i < players.length; i++)
        if (w.contains(r.players[i])) players[i],
    ];
  }

  /// True when the winner was decided by the tiebreaker.
  bool get wonOnTieBreak => leaders.length > 1 && winners.length < leaders.length;

  /// Best first, by total and tiebreak; equal players by name.
  List<Player> get ranked {
    final r = record();
    final results = {for (var i = 0; i < players.length; i++) players[i].id: r.players[i]};
    return [...players]..sort((a, b) {
        final ra = results[a.id]!, rb = results[b.id]!;
        if (r.ranksAbove(ra, rb)) return -1;
        if (r.ranksAbove(rb, ra)) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  /// 1 for the best; players the tiebreak doesn't separate share a rank.
  int rank(Player p) {
    final r = record();
    final mine = r.players[players.indexOf(p)];
    return 1 + r.players.where((o) => r.ranksAbove(o, mine)).length;
  }

  // ------------------------------------------------------------- persistence

  Map<String, dynamic> toJson() => {
        'g': game.toJson(),
        'p': players.map((p) => p.toJson()).toList(),
        's': scores,
        'tb': tieBreakValues,
        'r': pending,
        'e': finished,
        if (finishedAt != null) 't': finishedAt!.toIso8601String(),
      };

  factory CustomGame.fromJson(Map<String, dynamic> json) => CustomGame._(
        GameType.fromJson(json['g'] as Map<String, dynamic>),
        [for (final p in json['p'] as List) Player.fromJson(p as Map<String, dynamic>)],
        (json['s'] as Map).map(
          (id, s) => MapEntry(id as String, (s as List).map((v) => v as int?).toList()),
        ),
        (json['tb'] as Map).map((id, v) => MapEntry(id as String, v as int)),
        {
          for (final p in json['p'] as List) (p as Map)['id'] as String: null,
          ...?(json['r'] as Map?)?.map((id, v) => MapEntry(id as String, v as int?)),
        },
        json['e'] as bool,
        json['t'] == null ? null : DateTime.parse(json['t'] as String),
      );
}
