import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odin_score_keeper/games/game_type.dart';
import 'package:odin_score_keeper/games/games.dart';
import 'package:odin_score_keeper/games/sen/sen_game.dart';
import 'package:odin_score_keeper/games/sen/sen_game_screen.dart';
import 'package:odin_score_keeper/games/sen/sen_stats.dart';
import 'package:odin_score_keeper/models/player.dart';
import 'package:odin_score_keeper/stats/stats_storage.dart';
import 'package:odin_score_keeper/utils/game_state_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final anna = Player(id: 'a', name: 'Anna');
final ben = Player(id: 'b', name: 'Ben');
final cy = Player(id: 'c', name: 'Cy');

Finder inPad(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

/// Types [values] into the open score pad, one field each.
Future<void> enter(WidgetTester tester, List<int> values) async {
  for (final v in values) {
    for (final d in '$v'.split('')) {
      await tester.tap(inPad(find.text(d)));
    }
    await tester.pump();
    await tester.tap(inPad(find.byType(ElevatedButton)));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Sen is a built-in game', () {
    expect(GameType.values, contains(GameType.sen));
    expect(GameType.sen.isCustom, isFalse);
    expect(GameType.fromId('sen'), GameType.sen);
  });

  group('wake-up rule', () {
    test('strictly the fewest scores 0', () {
      expect(SenRules.roundScores({'a': 3, 'b': 10, 'c': 12}, 'a'), {'a': 0, 'b': 10, 'c': 12});
    });

    test('not the fewest adds 5 (the rulebook example)', () {
      expect(SenRules.roundScores({'a': 19, 'b': 16, 'c': 10, 'd': 11}, 'd'), {'a': 19, 'b': 16, 'c': 10, 'd': 16});
    });

    test('tied for the fewest: no penalty, ravens count', () {
      expect(SenRules.roundScores({'a': 4, 'b': 4, 'c': 9}, 'a')['a'], 4);
      expect(SenRules.wakeUpResult({'a': 4, 'b': 4}, 'a'), WakeUpResult.tie);
    });

    test('nobody said "Wake up!": everyone scores their ravens', () {
      expect(SenRules.roundScores({'a': 4, 'b': 2}, null), {'a': 4, 'b': 2});
      expect(SenRules.wakeUpResult({'a': 4, 'b': 2}, null), isNull);
    });
  });

  test('the game ends at 100, fewest wins, undo puts the round back', () {
    final g = SenGame([anna, ben]);
    g.ravens.addAll({'a': 30, 'b': 50});
    g.wakeUp = 'a';
    g.finishRound();
    expect(g.ravens.values, everyElement(isNull));
    expect(g.wakeUp, isNull);
    g.ravens.addAll({'a': 30, 'b': 50});
    g.wakeUp = 'b';
    g.finishRound();
    expect([g.total('a'), g.total('b')], [30, 105]);
    expect(g.finished, isTrue);
    expect(g.winners, [anna]);
    expect(g.record().players.map((p) => p.scores), [
      [0, 30],
      [50, 55],
    ]);

    g.undoRound();
    expect(g.finished, isFalse);
    expect(g.ravens, {'a': 30, 'b': 50});
    expect(g.wakeUp, 'b');

    final copy = SenGame.fromJson(jsonDecode(jsonEncode(g.toJson())));
    expect(copy.rounds.single.wakeUp, 'a');
    expect(copy.total('a'), 0);
    expect(copy.wakeUp, 'b');
  });

  test('awards', () {
    final g = SenGame([anna, ben, cy]);
    void round(Map<String, int> ravens, String? wakeUp) {
      g.ravens.addAll(ravens);
      g.wakeUp = wakeUp;
      g.finishRound();
    }

    round({'a': 40, 'b': 2, 'c': 30}, 'b'); // Anna last
    round({'a': 1, 'b': 9, 'c': 3}, 'a');
    round({'a': 1, 'b': 9, 'c': 3}, 'a');
    round({'a': 1, 'b': 50, 'c': 70}, 'b'); // Ben: 55, Cy reaches 100
    expect(g.finished, isTrue);
    expect(g.winners, [anna]);
    final awards = {for (final a in SenStats.awards(g)) a.title: a.detail};
    expect(awards['Early Bird'], 'Anna (2×)');
    expect(awards['Rude Awakening'], 'Ben');
    expect(awards['Nightmare'], 'Cy (70)');
    expect(awards['Comeback'], 'Anna');
  });

  testWidgets('a Sen round: mark who woke up, enter ravens, finish and resume', (tester) async {
    await tester.pumpWidget(MaterialApp(home: gameScreen(GameType.sen, [anna, ben])));
    await tester.pumpAndSettle();
    expect(find.text('Round 1 · ends at 100'), findsOneWidget);

    await tester.tap(find.byTooltip('Ben says "Wake up!"'));
    await tester.pump();
    expect(find.byTooltip('Ben said "Wake up!"'), findsOneWidget);

    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await enter(tester, [7]);
    expect(inPad(find.text('Ravens in round 1 · said "Wake up!"')), findsOneWidget);
    await enter(tester, [9]);
    // Ben said "Wake up!" without the fewest ravens: 9 + 5.
    expect(find.text('+14'), findsOneWidget);
    expect(find.text('9 + 5'), findsOneWidget);
    await tester.tap(find.text('Next round'));
    await tester.pumpAndSettle();
    expect(find.text('14'), findsOneWidget);

    // Resumes after a crash.
    final session = (await tester.runAsync(GameStateStorage.load))!;
    expect(session.game, GameType.sen);
    expect(resumeScreen(session), isA<SenGameScreen>());

    // Nobody said "Wake up!": asked before the round counts.
    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await enter(tester, [95, 3]);
    await tester.tap(find.text('Next round'));
    await tester.pumpAndSettle();
    expect(find.text('Nobody said "Wake up!"?'), findsOneWidget);
    await tester.tap(find.text('Pile ran out'));
    await tester.pumpAndSettle();

    expect(find.text('Ben wins! · 17'), findsOneWidget);
    final saved = (await tester.runAsync(() => StatsStorage.load(GameType.sen)))!;
    expect(saved.single.winners.single.name, 'Ben');
    expect(SenStats.recordLines(saved).first.value, '17 · Ben');
  });

  testWidgets('5 players fit a 360x640 phone, during and after the game', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final five = [for (var i = 0; i < 5; i++) Player(id: '$i', name: 'Player with a long name $i')];
    final g = SenGame(five);
    for (final p in five) {
      g.ravens[p.id] = 20;
    }
    g.wakeUp = '0';
    await tester.pumpWidget(MaterialApp(home: SenGameScreen(savedGame: g)));
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent, 0);
    expect(tester.takeException(), isNull);

    for (var r = 0; r < 5; r++) {
      await tester.tap(find.text('Next round'));
      await tester.pumpAndSettle();
      if (r < 4) {
        for (final p in five) {
          g.ravens[p.id] = 20 + r;
        }
        await tester.tap(find.byTooltip('Player with a long name 1 says "Wake up!"'));
        await tester.pumpAndSettle();
      }
    }
    expect(find.text('Game over'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
