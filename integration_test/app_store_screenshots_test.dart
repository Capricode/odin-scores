// Puts the app into the states shown in the App Store screenshots.
//
// Run on an iOS simulator (it shares the Mac's file system):
//   flutter test integration_test/app_store_screenshots_test.dart -d <udid> \
//     --dart-define=SHOT_DIR=/tmp/shots
// At each screen the test writes SHOT_DIR/req-<name> and waits for
// SHOT_DIR/ack-<name>; the host takes the screenshot with
// `xcrun simctl io <udid> screenshot` in between (see
// tool/app_store_screenshots.sh), so the status bar is included.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:odin_score_keeper/games/forest_shuffle/engine/forest_shuffle_engine.dart';
import 'package:odin_score_keeper/games/forest_shuffle/forest_shuffle_game.dart';
import 'package:odin_score_keeper/games/game_type.dart';
import 'package:odin_score_keeper/games/games.dart';
import 'package:odin_score_keeper/games/odin/odin_saved_game.dart';
import 'package:odin_score_keeper/main.dart';
import 'package:odin_score_keeper/models/player.dart';
import 'package:odin_score_keeper/screens/stats_screen.dart';
import 'package:odin_score_keeper/stats/game_record.dart';
import 'package:odin_score_keeper/utils/game_state_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screenshot_fixtures.dart';

const shotDir = String.fromEnvironment('SHOT_DIR');
const names = ['Anna', 'Ben', 'Chiara', 'Dario', 'Elif'];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    if (shotDir.isEmpty) return;
    await tester.runAsync(() async {
      File('$shotDir/req-$name').writeAsStringSync('');
      final ack = File('$shotDir/ack-$name');
      while (!ack.existsSync()) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
  }

  Future<void> start(WidgetTester tester, Widget app) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  Future<Widget> resumed(GameType game, Map<String, dynamic> state) async {
    await GameStateStorage.save(game, state);
    return OdinScoreKeeperApp(resumed: resumeScreen((await GameStateStorage.load())!));
  }

  testWidgets('App Store screenshots', timeout: Timeout.none, (tester) async {
    SharedPreferences.setMockInitialValues({'game_history': jsonEncode(history())});

    // 1. Odin, round 5 in progress.
    await start(
      tester,
      await resumed(GameType.odin, odinGame(
        rounds: [
          [2, 4, 0, 3, 1],
          [0, 2, 1, 5, 3],
          [3, 1, 0, 2, 4],
          [1, 5, 2, 0, 2],
        ],
        current: [1, null, 0, null, null],
      )),
    );
    await shot(tester, '01_odin_round');

    // 2. Entering a score.
    await tester.tap(find.text('Dario'));
    await shot(tester, '02_odin_score_entry');

    // 3. Odin game over with awards.
    await start(
      tester,
      await resumed(GameType.odin, odinGame(
        rounds: [
          [2, 4, 0, 3, 1],
          [0, 2, 1, 5, 3],
          [3, 1, 0, 2, 4],
          [1, 5, 2, 0, 2],
          [4, 0, 3, 1, 0],
          [0, 3, 2, 2, 0],
          [3, 2, 1, 3, 0],
        ],
        ended: true,
      )),
    );
    await shot(tester, '03_odin_game_over');

    // 4. Forest Shuffle, finished.
    final forests = {
      'a': ForestEntry(cards: forestCards(forest161), caveCount: 4),
      'b': ForestEntry(cards: forestCards(forest238), caveCount: 2),
      'd': ForestEntry(cards: forestCards(forest239b), caveCount: 0),
      'e': ForestEntry(cards: forestCards(forest239), caveCount: 3),
    };
    final forestPlayers = [
      Player(id: 'a', name: 'Anna'),
      Player(id: 'b', name: 'Ben'),
      Player(id: 'd', name: 'Dario'),
      Player(id: 'e', name: 'Elif'),
    ];
    await start(
      tester,
      await resumed(
        GameType.forestShuffle,
        ForestShuffleSavedGame(
          players: forestPlayers,
          forests: forests,
          finished: true,
          finishedAt: DateTime(2026, 12, 20, 21, 30),
        ).toJson(),
      ),
    );
    await shot(tester, '04_forest_results');

    // 5. Points of one forest.
    await tester.tap(find.text('Elif'));
    await shot(tester, '05_forest_breakdown');

    // 6. Checking a detected forest before the game is finished.
    await start(
      tester,
      await resumed(
        GameType.forestShuffle,
        ForestShuffleSavedGame(
          players: forestPlayers,
          forests: {'a': forests['a']!, 'b': forests['b']!},
          finished: false,
        ).toJson(),
      ),
    );
    await tester.tap(find.text('Ben'));
    await shot(tester, '06_forest_editor');

    // 7. Statistics.
    await start(tester, MaterialApp(debugShowCheckedModeBanner: false, theme: appTheme, home: const StatsScreen(game: GameType.odin)));
    await shot(tester, '07_odin_stats');
  });
}

List<ForestCard> forestCards(String json) => PlayerForest.fromPredictions(
      '',
      Prediction.listFromJson(jsonDecode(json) as Map<String, dynamic>),
    ).cards;

/// Odin state with [rounds] finished (one score per player in [names] order)
/// and the scores entered so far in the current round.
Map<String, dynamic> odinGame({
  required List<List<int>> rounds,
  List<int?>? current,
  bool ended = false,
}) {
  final ids = [for (var i = 0; i < names.length; i++) 'p$i'];
  return SavedGame(
    players: [
      for (var i = 0; i < names.length; i++)
        Player(id: ids[i], name: names[i], scores: [for (final r in rounds) r[i]]),
    ],
    leftPlayers: [],
    leavingIds: {},
    currentRoundScores: {
      for (var i = 0; i < names.length; i++) ids[i]: ended ? null : current?[i],
    },
    gameEnded: ended,
    currentRound: ended ? rounds.length : rounds.length + 1,
    startPlayerIndex: (ended ? rounds.length - 1 : rounds.length) % names.length,
    roundHistory: [
      for (var r = 0; r < rounds.length; r++)
        RoundSnapshot(
          scores: {for (var i = 0; i < names.length; i++) ids[i]: rounds[r][i]},
          startPlayerIndex: r % names.length,
          roundNumber: r + 1,
        ),
    ],
  ).toJson();
}

/// Finished games of the last two months. Chiara won the last three Odin
/// games, so she has a win streak.
List<Map<String, dynamic>> history() {
  final random = Random(7);
  final skill = {'Anna': 1.0, 'Ben': 1.3, 'Chiara': 0.8, 'Dario': 1.1, 'Elif': 1.0};
  final games = <GameRecord>[];
  var day = DateTime(2026, 10, 20, 20);
  for (var g = 0; g < 26; g++) {
    day = day.add(Duration(days: 2 + random.nextInt(2)));
    final players = names.where((_) => random.nextDouble() < 0.85).toList();
    if (players.length < 3) players.addAll(names.where((n) => !players.contains(n)).take(3 - players.length));
    final streak = g >= 23;
    if (streak && !players.contains('Chiara')) players.add('Chiara');
    final scores = {for (final p in players) p: <int>[]};
    int total(String p) => scores[p]!.fold(0, (a, b) => a + b);
    // At least four rounds, so no game ends with a tiny winning score.
    while (scores[players.first]!.length < 4 || scores.keys.every((p) => total(p) < 15)) {
      for (final p in players) {
        var s = (random.nextDouble() * 4.2 * skill[p]!).floor().clamp(0, 9);
        if (random.nextDouble() < 0.02) s = 6 + random.nextInt(4);
        if (streak && p == 'Chiara') s = random.nextInt(2);
        scores[p]!.add(s);
      }
    }
    games.add(GameRecord(
      game: GameType.odin,
      playedAt: day,
      players: [for (final p in players) PlayerResult(name: p, scores: scores[p]!)],
    ));
  }
  for (var g = 0; g < 6; g++) {
    games.add(GameRecord(
      game: GameType.forestShuffle,
      playedAt: DateTime(2026, 11, 1 + g * 5, 21),
      players: [
        for (final p in ['Anna', 'Ben', 'Elif']) PlayerResult(name: p, scores: [120 + random.nextInt(120)]),
      ],
    ));
  }
  games.sort((a, b) => a.playedAt.compareTo(b.playedAt));
  return [for (final g in games) g.toJson()];
}
