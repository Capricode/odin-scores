import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odin_score_keeper/games/custom/custom_game.dart';
import 'package:odin_score_keeper/games/custom/custom_game_storage.dart';
import 'package:odin_score_keeper/games/custom/custom_stats.dart';
import 'package:odin_score_keeper/games/game_type.dart';
import 'package:odin_score_keeper/models/player.dart';
import 'package:odin_score_keeper/stats/game_record.dart';
import 'package:odin_score_keeper/stats/stats_calculator.dart';
import 'package:odin_score_keeper/stats/stats_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameType roundsGame({
  EndRule end = EndRule.manual,
  int endValue = 0,
  bool lowestWins = false,
  TieBreaker tie = TieBreaker.none,
}) =>
    GameType.custom(
      id: 'custom:rounds',
      name: 'Rummy',
      emoji: '🃏',
      color: Colors.blue,
      lowestWins: lowestWins,
      rules: CustomRules(mode: ScoringMode.rounds, endRule: end, endValue: endValue, tieBreaker: tie),
    );

const cats = [
  Category(id: 'b', name: 'Birds'),
  Category(id: 'e', name: 'Eggs'),
  Category(id: 'f', name: 'Food', negative: true),
];

GameType categoriesGame({TieBreaker tie = TieBreaker.none}) => GameType.custom(
      id: 'custom:cats',
      name: 'Birds',
      emoji: '🦜',
      color: Colors.teal,
      lowestWins: false,
      rules: CustomRules(mode: ScoringMode.categories, categories: cats, tieBreaker: tie),
    );

final anna = Player(id: 'a', name: 'Anna');
final ben = Player(id: 'b', name: 'Ben');
final cy = Player(id: 'c', name: 'Cy');

void main() {
  group('end rules', () {
    test('target score ends after the round in which it is reached', () {
      final g = CustomGame(roundsGame(end: EndRule.targetScore, endValue: 20), [anna, ben]);
      g.addRound({'a': 10, 'b': 5});
      expect(g.endReached, isFalse);
      g.addRound({'a': 10, 'b': 5});
      expect(g.endReached, isTrue);
    });

    test('fixed rounds end after the last round', () {
      final g = CustomGame(roundsGame(end: EndRule.fixedRounds, endValue: 2), [anna, ben]);
      g.addRound({'a': 1, 'b': 2});
      expect(g.endReached, isFalse);
      g.addRound({'a': 1, 'b': 2});
      expect(g.endReached, isTrue);
      g.undoRound();
      expect(g.endReached, isFalse);
    });

    test('a round is entered in pending, committed, and undone back into pending', () {
      final g = CustomGame(roundsGame(), [anna, ben]);
      g.pending['a'] = 4;
      expect(g.hasPending, isTrue);
      expect(g.pendingComplete, isFalse);
      g.pending['b'] = -2;
      expect(g.pendingComplete, isTrue);
      g.commitRound();
      expect(g.roundCount, 1);
      expect(g.total('b'), -2);
      expect(g.hasPending, isFalse);

      final restored = CustomGame.fromJson(g.toJson());
      restored.undoRound();
      expect(restored.roundCount, 0);
      expect(restored.pending, {'a': 4, 'b': -2});
      expect(CustomGame.fromJson(restored.toJson()).pending, {'a': 4, 'b': -2});
    });

    test('manual games never end by themselves', () {
      final g = CustomGame(roundsGame(), [anna, ben]);
      for (var i = 0; i < 50; i++) {
        g.addRound({'a': 100, 'b': 100});
      }
      expect(g.endReached, isFalse);
    });
  });

  group('winners and tiebreak', () {
    test('lowest wins', () {
      final g = CustomGame(roundsGame(lowestWins: true), [anna, ben]);
      g.addRound({'a': 3, 'b': 7});
      expect(g.winners, [anna]);
    });

    test('without a tiebreaker a tie is a shared win', () {
      final g = CustomGame(roundsGame(), [anna, ben, cy]);
      g.addRound({'a': 5, 'b': 5, 'c': 1});
      expect(g.winners, [anna, ben]);
      expect(g.missingTieBreakValues, isEmpty);
    });

    test('an entered value breaks a tie, asked only of the tied leaders', () {
      final g = CustomGame(
        roundsGame(tie: const TieBreaker(kind: TieBreakKind.value, label: 'Cards left', highestWins: false)),
        [anna, ben, cy],
      );
      g.addRound({'a': 5, 'b': 5, 'c': 1});
      expect(g.missingTieBreakValues, [anna, ben]);
      g.tieBreakValues.addAll({'a': 4, 'b': 2});
      expect(g.missingTieBreakValues, isEmpty);
      expect(g.winners, [ben]);
      expect(g.wonOnTieBreak, isTrue);
      expect(g.ranked, [ben, anna, cy]);

      final r = g.record();
      expect(r.winners.single.name, 'Ben');
      expect(r.players.last.tieBreak, isNull, reason: 'Cy was not tied');
    });

    test('an equal tiebreak is still a shared win', () {
      final g = CustomGame(roundsGame(tie: const TieBreaker(kind: TieBreakKind.value)), [anna, ben]);
      g.addRound({'a': 5, 'b': 5});
      g.tieBreakValues.addAll({'a': 2, 'b': 2});
      expect(g.winners, [anna, ben]);
      expect(g.wonOnTieBreak, isFalse);
    });

    test('a category breaks a tie', () {
      final g = CustomGame(
        categoriesGame(tie: const TieBreaker(kind: TieBreakKind.category, categoryId: 'e')),
        [anna, ben],
      );
      // Anna 10+2-0 = 12, Ben 6+8-2 = 12: Ben has more eggs.
      for (final (i, v) in [10, 2, 0].indexed) {
        g.setScore('a', i, v);
      }
      for (final (i, v) in [6, 8, -2].indexed) {
        g.setScore('b', i, v);
      }
      expect(g.complete, isTrue);
      expect(g.total('b'), 12);
      expect(g.winners, [ben]);
    });

    test('the record decides the same way after a round trip', () {
      final g = CustomGame(
        roundsGame(lowestWins: true, tie: const TieBreaker(kind: TieBreakKind.value, highestWins: false)),
        [anna, ben],
      );
      g.addRound({'a': 5, 'b': 5});
      g.tieBreakValues.addAll({'a': 1, 'b': 2});
      final copy = GameRecord.fromJson(jsonDecode(jsonEncode(g.record().toJson())));
      expect(copy.lowestWins, isTrue);
      expect(copy.tieBreakHighestWins, isFalse);
      expect(copy.winners.single.name, 'Anna');
    });

    test('the nemesis counts a tie lost on the tiebreak', () {
      final records = [
        for (var d = 1; d <= 3; d++)
          GameRecord(
            game: roundsGame(),
            playedAt: DateTime(2026, 1, d),
            lowestWins: false,
            players: const [
              PlayerResult(name: 'Anna', scores: [5], tieBreak: 1),
              PlayerResult(name: 'Ben', scores: [5], tieBreak: 3),
            ],
          ),
      ];
      final n = StatsCalculator.nemeses(records).single;
      expect(n.player, 'Anna');
      expect(n.nemeses, ['Ben']);
    });
  });

  test('categories count as unentered until every score is in', () {
    final g = CustomGame(categoriesGame(), [anna, ben]);
    expect(g.playersComplete, 0);
    g.setScore('a', 0, 3);
    g.setScore('a', 1, 0);
    g.setScore('a', 2, 0);
    expect(g.playersComplete, 1);
    expect(g.complete, isFalse);
  });

  test('a game in progress survives a round trip, rules included', () {
    final g = CustomGame(categoriesGame(tie: const TieBreaker(kind: TieBreakKind.category, categoryId: 'b')), [anna, ben]);
    g.setScore('a', 2, -4);
    g.tieBreakValues['a'] = 3;
    final copy = CustomGame.fromJson(jsonDecode(jsonEncode(g.toJson())));
    expect(copy.game.name, 'Birds');
    expect(copy.rules.categories.map((c) => c.name), ['Birds', 'Eggs', 'Food']);
    expect(copy.rules.categories.last.negative, isTrue);
    expect(copy.rules.tieBreaker.categoryId, 'b');
    expect(copy.scores['a'], [null, null, -4]);
    expect(copy.tieBreakValues, {'a': 3});
  });

  group('storage', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      GameType.userGames = [];
    });

    test('custom games are saved, loaded and deleted with their stats', () async {
      final game = roundsGame();
      await CustomGameStorage.save(game);
      await CustomGameStorage.save(game.copyCustom(name: 'Gin Rummy'));
      GameType.userGames = [];
      await CustomGameStorage.load();
      expect(GameType.userGames.single.name, 'Gin Rummy');
      expect(GameType.byId(game.id)?.rules?.mode, ScoringMode.rounds);

      await StatsStorage.saveGame(GameRecord(game: game, playedAt: DateTime(2026), players: const []));
      await StatsStorage.saveGame(GameRecord(game: GameType.odin, playedAt: DateTime(2026), players: const []));
      await CustomGameStorage.delete(game);
      expect(GameType.userGames, isEmpty);
      expect(await StatsStorage.load(game), isEmpty);
      expect((await StatsStorage.load(GameType.odin)).length, 1);
    });

    test('records of an unknown game are not mixed up with Odin', () {
      final r = GameRecord.fromJson({'g': 'custom:gone', 't': '2026-01-01T00:00:00.000', 'p': []});
      expect(r.game, isNot(GameType.odin));
      expect(r.game.id, 'custom:gone');
    });

    test('export and import bring the custom games along', () async {
      final game = categoriesGame();
      await CustomGameStorage.save(game);
      await StatsStorage.saveGame(GameRecord(
        game: game,
        playedAt: DateTime(2026),
        categories: const ['Birds', 'Eggs', 'Food'],
        players: const [PlayerResult(name: 'A', scores: [1, 2, 0])],
      ));
      final export = await StatsStorage.exportJson();

      SharedPreferences.setMockInitialValues({});
      GameType.userGames = [];
      expect(await StatsStorage.importJson(export), 1);
      expect(GameType.byId(game.id)?.name, 'Birds');
      GameType.userGames = [];
      await CustomGameStorage.load();
      expect(GameType.byId(game.id)?.rules?.categories.length, 3);
      expect((await StatsStorage.load(game)).single.categories, ['Birds', 'Eggs', 'Food']);
    });
  });

  test('records match categories by name', () {
    final game = categoriesGame();
    final lines = CustomStats.recordLines(game, [
      GameRecord(
        game: game,
        playedAt: DateTime(2026),
        categories: const ['Eggs', 'Birds'],
        players: const [
          PlayerResult(name: 'Anna', scores: [9, 1]),
          PlayerResult(name: 'Ben', scores: [2, 20]),
        ],
      ),
    ]);
    final byTitle = {for (final l in lines) l.title: l.value};
    expect(byTitle['🏆 Highest score'], '22 · Ben');
    expect(byTitle['⭐ Most points from Birds'], '20 · Ben');
    expect(byTitle['⭐ Most points from Eggs'], '9 · Anna');
    expect(byTitle.containsKey('⭐ Least lost to Food'), isFalse);
  });
}
