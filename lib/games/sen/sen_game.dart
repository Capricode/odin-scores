import 'dart:math';

import '../../models/player.dart';
import '../../stats/game_record.dart';
import '../game_type.dart';

/// Sen (Nasza Księgarnia): every round each player counts the ravens in
/// their dream. The player who said "Wake up!" scores 0 with strictly the
/// fewest ravens, keeps their ravens when tied for the fewest, and adds
/// [penalty] otherwise. The game ends when someone reaches [target]; the
/// fewest ravens wins and ties share the win.
class SenRules {
  static const int penalty = 5;
  static const int target = 100;

  /// How [wakeUp] did against the others; null when nobody ended the round.
  static WakeUpResult? wakeUpResult(Map<String, int> ravens, String? wakeUp) {
    final caller = ravens[wakeUp];
    final others = [
      for (final e in ravens.entries)
        if (e.key != wakeUp) e.value,
    ];
    if (caller == null || others.isEmpty) return null;
    final fewest = others.reduce(min);
    if (caller < fewest) return WakeUpResult.success;
    if (caller == fewest) return WakeUpResult.tie;
    return WakeUpResult.penalty;
  }

  /// What each player scores, by player id. [wakeUp] is the id of the player
  /// who ended the round, or null when nobody did (the draw pile ran out).
  static Map<String, int> roundScores(Map<String, int> ravens, String? wakeUp) {
    final scores = Map.of(ravens);
    switch (wakeUpResult(ravens, wakeUp)) {
      case WakeUpResult.success:
        scores[wakeUp!] = 0;
      case WakeUpResult.penalty:
        scores[wakeUp!] = ravens[wakeUp]! + penalty;
      case WakeUpResult.tie || null:
        break;
    }
    return scores;
  }
}

/// How the player who said "Wake up!" did.
enum WakeUpResult { success, tie, penalty }

/// One finished round.
class SenRound {
  /// Ravens counted, by player id.
  final Map<String, int> ravens;

  /// The player who said "Wake up!", or null.
  final String? wakeUp;

  const SenRound(this.ravens, this.wakeUp);

  Map<String, int> get scores => SenRules.roundScores(ravens, wakeUp);

  WakeUpResult? get wakeUpResult => SenRules.wakeUpResult(ravens, wakeUp);

  Map<String, dynamic> toJson() => {'r': ravens, if (wakeUp != null) 'w': wakeUp};

  factory SenRound.fromJson(Map<String, dynamic> json) => SenRound(
        (json['r'] as Map).map((k, v) => MapEntry(k as String, v as int)),
        json['w'] as String?,
      );
}

/// A Sen game: finished rounds plus the round being entered. Saved after
/// every change so the game survives an app crash.
class SenGame {
  final List<Player> players;
  final List<SenRound> rounds;

  /// The round being entered: ravens by player id (null = not yet entered).
  final Map<String, int?> ravens;
  String? wakeUp;

  SenGame(List<Player> players)
      : players = List.of(players),
        rounds = [],
        ravens = {for (final p in players) p.id: null};

  SenGame._(this.players, this.rounds, this.ravens, this.wakeUp);

  int get roundNumber => rounds.length + 1;

  int total(String playerId) => rounds.fold(0, (sum, r) => sum + (r.scores[playerId] ?? 0));

  bool get allEntered => ravens.values.every((v) => v != null);

  bool get hasInput => wakeUp != null || ravens.values.any((v) => v != null);

  bool get finished => players.any((p) => total(p.id) >= SenRules.target);

  /// What each player would score this round with what is entered so far.
  Map<String, int>? get preview {
    if (!allEntered) return null;
    return SenRules.roundScores({for (final e in ravens.entries) e.key: e.value!}, wakeUp);
  }

  void toggleWakeUp(String playerId) => wakeUp = wakeUp == playerId ? null : playerId;

  void finishRound() {
    rounds.add(SenRound({for (final e in ravens.entries) e.key: e.value!}, wakeUp));
    for (final id in ravens.keys) {
      ravens[id] = null;
    }
    wakeUp = null;
  }

  /// Takes the last round back for correction.
  void undoRound() {
    final last = rounds.removeLast();
    ravens.addAll(last.ravens);
    wakeUp = last.wakeUp;
  }

  /// Fewest ravens; ties share the win. Empty until the game is over.
  List<Player> get winners {
    if (!finished) return [];
    final best = players.map((p) => total(p.id)).reduce(min);
    return players.where((p) => total(p.id) == best).toList();
  }

  /// Fewest ravens first, then by name.
  List<Player> get ranked => [...players]..sort((a, b) {
      final byTotal = total(a.id).compareTo(total(b.id));
      return byTotal != 0 ? byTotal : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  GameRecord record() => GameRecord(
        game: GameType.sen,
        playedAt: DateTime.now(),
        players: [
          for (final p in players) PlayerResult(name: p.name, scores: [for (final r in rounds) r.scores[p.id] ?? 0]),
        ],
      );

  SenGame newGame() => SenGame(players);

  Map<String, dynamic> toJson() => {
        'p': players.map((p) => p.toJson()).toList(),
        'h': rounds.map((r) => r.toJson()).toList(),
        'c': ravens,
        if (wakeUp != null) 'w': wakeUp,
      };

  factory SenGame.fromJson(Map<String, dynamic> json) => SenGame._(
        [for (final p in json['p'] as List) Player.fromJson(p as Map<String, dynamic>)],
        [for (final r in json['h'] as List) SenRound.fromJson(r as Map<String, dynamic>)],
        (json['c'] as Map).map((k, v) => MapEntry(k as String, v as int?)),
        json['w'] as String?,
      );
}
