import 'package:flutter/material.dart';

/// How a custom game is scored.
enum ScoringMode {
  /// A score per player every round; totals add up as you go.
  rounds,

  /// Points per category, counted once at the end of the game.
  categories,
}

/// When a round-based custom game ends.
enum EndRule {
  /// The players tap "Finish game".
  manual,

  /// After the round in which someone reaches [CustomRules.endValue] points.
  targetScore,

  /// After [CustomRules.endValue] rounds.
  fixedRounds,
}

/// How a tie for first place is settled.
enum TieBreakKind {
  /// Tied players share the win.
  shared,

  /// The tied players enter one more number, e.g. leftover resources.
  value,

  /// The tied player with the most (or fewest) points in one category wins.
  category,
}

class TieBreaker {
  final TieBreakKind kind;

  /// What is entered for [TieBreakKind.value], e.g. "Leftover resources".
  final String label;

  /// The [Category.id] compared for [TieBreakKind.category].
  final String? categoryId;

  /// True when the higher value wins the tie.
  final bool highestWins;

  const TieBreaker({
    this.kind = TieBreakKind.shared,
    this.label = '',
    this.categoryId,
    this.highestWins = true,
  });

  static const none = TieBreaker();

  Map<String, dynamic> toJson() => {
        'k': kind.name,
        if (label.isNotEmpty) 'l': label,
        if (categoryId != null) 'c': categoryId,
        'h': highestWins,
      };

  factory TieBreaker.fromJson(Map<String, dynamic>? json) {
    if (json == null) return none;
    return TieBreaker(
      kind: TieBreakKind.values.firstWhere((k) => k.name == json['k'], orElse: () => TieBreakKind.shared),
      label: json['l'] as String? ?? '',
      categoryId: json['c'] as String?,
      highestWins: json['h'] as bool? ?? true,
    );
  }
}

/// A scoring category of a [ScoringMode.categories] game.
class Category {
  /// Stable while the game is edited, so the tiebreaker can refer to it.
  final String id;
  final String name;

  /// Points entered here are subtracted from the total.
  final bool negative;

  const Category({required this.id, required this.name, this.negative = false});

  Category copyWith({String? name, bool? negative}) =>
      Category(id: id, name: name ?? this.name, negative: negative ?? this.negative);

  Map<String, dynamic> toJson() => {'id': id, 'n': name, if (negative) 'neg': true};

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        name: json['n'] as String,
        negative: json['neg'] as bool? ?? false,
      );
}

/// The rules of a game the user set up in the app.
class CustomRules {
  final ScoringMode mode;

  /// Rounds mode only.
  final EndRule endRule;
  final int endValue;

  /// Lets players enter negative points.
  final bool allowNegative;

  /// Categories mode only, in the order they are entered.
  final List<Category> categories;

  final TieBreaker tieBreaker;

  const CustomRules({
    required this.mode,
    this.endRule = EndRule.manual,
    this.endValue = 0,
    this.allowNegative = false,
    this.categories = const [],
    this.tieBreaker = TieBreaker.none,
  });

  Category? categoryById(String? id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'm': mode.name,
        'e': endRule.name,
        'ev': endValue,
        'neg': allowNegative,
        'c': categories.map((c) => c.toJson()).toList(),
        'tb': tieBreaker.toJson(),
      };

  factory CustomRules.fromJson(Map<String, dynamic> json) => CustomRules(
        mode: ScoringMode.values.firstWhere((m) => m.name == json['m'], orElse: () => ScoringMode.rounds),
        endRule: EndRule.values.firstWhere((e) => e.name == json['e'], orElse: () => EndRule.manual),
        endValue: json['ev'] as int? ?? 0,
        allowNegative: json['neg'] as bool? ?? false,
        categories: [
          for (final c in json['c'] as List? ?? const []) Category.fromJson(c as Map<String, dynamic>),
        ],
        tieBreaker: TieBreaker.fromJson(json['tb'] as Map<String, dynamic>?),
      );
}

/// A game the app can keep score for: one of the built-in games or a game the
/// user set up ([rules] is then set). Games are equal when their ids are.
class GameType {
  /// Stable id used in saved data. Never change it.
  final String id;
  final String name;

  /// Picture of the game box (publisher artwork), shown in the game picker.
  /// Custom games have none and show [emoji] instead.
  final String? box;
  final String emoji;
  final Color color;

  /// Odin: lowest total wins. Forest Shuffle: highest total wins.
  final bool lowestWins;
  final int minPlayers;
  final int? maxPlayers;

  /// Set for games the user created.
  final CustomRules? rules;

  const GameType._({
    required this.id,
    required this.name,
    this.box,
    required this.emoji,
    required this.color,
    required this.lowestWins,
    required this.minPlayers,
    this.maxPlayers,
  }) : rules = null;

  const GameType.custom({
    required this.id,
    required this.name,
    required this.emoji,
    required this.color,
    required this.lowestWins,
    required CustomRules this.rules,
  })  : box = null,
        minPlayers = 1,
        maxPlayers = null;

  static const odin = GameType._(
    id: 'odin',
    name: 'Odin',
    box: 'assets/boxes/odin.png',
    emoji: '🃏',
    color: Colors.deepPurple,
    lowestWins: true,
    minPlayers: 2,
  );

  static const forestShuffle = GameType._(
    id: 'forest_shuffle',
    name: 'Forest Shuffle',
    box: 'assets/boxes/forest_shuffle.jpg',
    emoji: '🌲',
    color: Colors.green,
    lowestWins: false,
    minPlayers: 2,
    maxPlayers: 5,
  );

  static const sen = GameType._(
    id: 'sen',
    name: 'Sen',
    emoji: '💤',
    color: Colors.indigo,
    lowestWins: true,
    minPlayers: 2,
    maxPlayers: 5,
  );

  static const List<GameType> builtIn = [odin, forestShuffle, sen];

  static List<GameType> _userGames = const [];

  /// The games the user created, as loaded by `CustomGameStorage`.
  static List<GameType> get userGames => _userGames;
  static set userGames(List<GameType> games) => _userGames = List.unmodifiable(games);

  static List<GameType> get values => [...builtIn, ..._userGames];

  bool get isCustom => rules != null;

  /// True when [a] is a better total than [b].
  bool beats(int a, int b) => lowestWins ? a < b : a > b;

  /// The known game with [id], or null.
  static GameType? byId(String? id) {
    for (final g in values) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// The game of saved data. A missing id means Odin, the only game before
  /// multi-game support existed. An unknown id (a deleted custom game) keeps
  /// its id so its data is never mixed up with another game.
  static GameType fromId(String? id) {
    if (id == null) return odin;
    return byId(id) ??
        GameType._(
          id: id,
          name: 'Deleted game',
          emoji: '❔',
          color: Colors.grey,
          lowestWins: false,
          minPlayers: 1,
        );
  }

  GameType copyCustom({
    String? name,
    String? emoji,
    Color? color,
    bool? lowestWins,
    CustomRules? rules,
  }) =>
      GameType.custom(
        id: id,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        color: color ?? this.color,
        lowestWins: lowestWins ?? this.lowestWins,
        rules: rules ?? this.rules!,
      );

  /// Custom games only.
  Map<String, dynamic> toJson() => {
        'id': id,
        'n': name,
        'e': emoji,
        'c': color.toARGB32(),
        'lw': lowestWins,
        'r': rules!.toJson(),
      };

  factory GameType.fromJson(Map<String, dynamic> json) => GameType.custom(
        id: json['id'] as String,
        name: json['n'] as String,
        emoji: json['e'] as String,
        color: Color(json['c'] as int),
        lowestWins: json['lw'] as bool,
        rules: CustomRules.fromJson(json['r'] as Map<String, dynamic>),
      );

  @override
  bool operator ==(Object other) => other is GameType && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'GameType($id)';
}
