import '../games/game_type.dart';

/// Case-insensitive identity used to recognise a player across games.
String nameKey(String name) => name.trim().toLowerCase();

class PlayerResult {
  final String name;

  /// One entry per round the player took part in (index 0 = round 1), or one
  /// entry per scoring category for games counted at the end.
  final List<int> scores;

  /// True when the player left before the game finished.
  final bool dnf;

  /// Tiebreak value, only set for players who were tied for first place
  /// (or for everyone when it comes from a category).
  final int? tieBreak;

  const PlayerResult({
    required this.name,
    required this.scores,
    this.dnf = false,
    this.tieBreak,
  });

  int get total => scores.fold(0, (sum, s) => sum + s);

  Map<String, dynamic> toJson() => {
        'n': name,
        's': scores,
        'd': dnf,
        if (tieBreak != null) 'tb': tieBreak,
      };

  factory PlayerResult.fromJson(Map<String, dynamic> json) => PlayerResult(
        name: json['n'] as String,
        scores: (json['s'] as List).map((e) => e as int).toList(),
        dnf: json['d'] as bool? ?? false,
        tieBreak: json['tb'] as int?,
      );
}

class GameRecord {
  final GameType game;
  final DateTime playedAt;
  final List<PlayerResult> players;

  /// Rules at the time the game was played, so editing a custom game later
  /// doesn't change past results. Null means the rules of [game].
  final bool? _lowestWins;

  /// True when the higher [PlayerResult.tieBreak] wins a tie.
  final bool tieBreakHighestWins;

  /// Names of the scores of a game counted at the end, in [PlayerResult.scores]
  /// order. Null for round-based games and built-in games.
  final List<String>? categories;

  const GameRecord({
    this.game = GameType.odin,
    required this.playedAt,
    required this.players,
    bool? lowestWins,
    this.tieBreakHighestWins = true,
    this.categories,
  }) : _lowestWins = lowestWins;

  bool get lowestWins => _lowestWins ?? game.lowestWins;

  List<PlayerResult> get finishers => players.where((p) => !p.dnf).toList();

  /// True when [a] finished ahead of [b]: a better total or, on equal
  /// totals, a better tiebreak value.
  bool ranksAbove(PlayerResult a, PlayerResult b) {
    if (a.total != b.total) return lowestWins ? a.total < b.total : a.total > b.total;
    final ta = a.tieBreak, tb = b.tieBreak;
    if (ta == null || tb == null || ta == tb) return false;
    return tieBreakHighestWins ? ta > tb : ta < tb;
  }

  /// Finishers nobody ranks above; ties that the tiebreaker doesn't settle
  /// share the win.
  List<PlayerResult> get winners {
    final f = finishers;
    return f.where((p) => !f.any((o) => ranksAbove(o, p))).toList();
  }

  int get rounds => players.fold(
        0,
        (max, p) => p.scores.length > max ? p.scores.length : max,
      );

  Map<String, dynamic> toJson() => {
        'g': game.id,
        't': playedAt.toIso8601String(),
        'p': players.map((p) => p.toJson()).toList(),
        if (_lowestWins != null) 'lw': _lowestWins,
        if (!tieBreakHighestWins) 'tbh': false,
        if (categories != null) 'c': categories,
      };

  factory GameRecord.fromJson(Map<String, dynamic> json) => GameRecord(
        game: GameType.fromId(json['g'] as String?),
        playedAt: DateTime.parse(json['t'] as String),
        players: (json['p'] as List)
            .map((e) => PlayerResult.fromJson(e as Map<String, dynamic>))
            .toList(),
        lowestWins: json['lw'] as bool?,
        tieBreakHighestWins: json['tbh'] as bool? ?? true,
        categories: (json['c'] as List?)?.map((e) => e as String).toList(),
      );
}
