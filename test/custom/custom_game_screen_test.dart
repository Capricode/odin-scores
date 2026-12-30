import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odin_score_keeper/games/custom/custom_game_editor.dart';
import 'package:odin_score_keeper/games/custom/custom_game_screen.dart';
import 'package:odin_score_keeper/games/game_type.dart';
import 'package:odin_score_keeper/games/game_picker.dart';
import 'package:odin_score_keeper/games/games.dart';
import 'package:odin_score_keeper/models/player.dart';
import 'package:odin_score_keeper/stats/stats_storage.dart';
import 'package:odin_score_keeper/utils/game_state_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final players = [Player(id: 'a', name: 'Anna'), Player(id: 'b', name: 'Ben')];

Finder inPad(Finder f) => find.descendant(of: find.byType(BottomSheet).last, matching: f);

/// Types [values] into the open score pad, one field each, then confirms.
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GameType.userGames = [];
  });

  testWidgets('a round game ends at the target score and breaks the tie', (tester) async {
    const game = GameType.custom(
      id: 'custom:r',
      name: 'Rummy',
      emoji: '🃏',
      color: Colors.blue,
      lowestWins: false,
      rules: CustomRules(
        mode: ScoringMode.rounds,
        endRule: EndRule.targetScore,
        endValue: 20,
        tieBreaker: TieBreaker(kind: TieBreakKind.value, label: 'Cards left', highestWins: false),
      ),
    );
    await tester.pumpWidget(MaterialApp(home: CustomGameScreen(gameType: game, initialPlayers: players)));
    await tester.pumpAndSettle();
    expect(find.text('Round 1 · ends at 20 points'), findsOneWidget);

    expect(find.text('Enter everyone\'s points to continue'), findsOneWidget);

    // Tapping Ben starts with Ben and goes on to Anna.
    await tester.tap(find.text('Ben'));
    await tester.pumpAndSettle();
    expect(inPad(find.text('Next: Anna')), findsOneWidget);
    await enter(tester, [8, 12]);
    expect(find.text('+12'), findsOneWidget);
    await tester.tap(find.text('Next round'));
    await tester.pumpAndSettle();
    expect(find.text('Round 2 · ends at 20 points'), findsOneWidget);

    // Undo puts the round back for correcting.
    await tester.tap(find.byTooltip('Undo round 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo round'));
    await tester.pumpAndSettle();
    expect(find.text('Round 1 · ends at 20 points'), findsOneWidget);
    expect(find.text('+8'), findsOneWidget);
    await tester.tap(find.text('Next round'));
    await tester.pumpAndSettle();

    // Both reach 20: a tie, so the tiebreak is asked right away.
    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await enter(tester, [8, 12]);
    await tester.tap(find.text('Next round'));
    await tester.pumpAndSettle();
    expect(inPad(find.text('Cards left · less wins the tie')), findsOneWidget);
    await enter(tester, [3, 1]);

    expect(find.text('Ben wins! · 20'), findsOneWidget);
    expect(find.text('Tie broken by cards left'), findsOneWidget);

    final saved = (await tester.runAsync(() => StatsStorage.load(game)))!;
    expect(saved.single.winners.single.name, 'Ben');
    expect(saved.single.players.map((p) => p.scores), [[12, 8], [8, 12]]);

    // A correction in the rounds table replaces the saved game.
    await tester.tap(find.byTooltip('All rounds'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(DataTable), matching: find.text('12')).first);
    await tester.pumpAndSettle();
    await enter(tester, [13]);
    expect(find.descendant(of: find.byType(DataTable), matching: find.text('21')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Anna wins! · 21'), findsOneWidget);
    final corrected = (await tester.runAsync(() => StatsStorage.load(game)))!;
    expect(corrected.single.winners.single.name, 'Anna');
  });

  testWidgets('a game counted at the end is entered per player and resumes', (tester) async {
    const game = GameType.custom(
      id: 'custom:c',
      name: 'Birds',
      emoji: '🦜',
      color: Colors.teal,
      lowestWins: false,
      rules: CustomRules(
        mode: ScoringMode.categories,
        categories: [
          Category(id: 'b', name: 'Birds'),
          Category(id: 'f', name: 'Food', negative: true),
        ],
      ),
    );
    await tester.pumpWidget(MaterialApp(home: CustomGameScreen(gameType: game, initialPlayers: players)));
    await tester.pumpAndSettle();
    expect(find.text('Enter all scores to finish (0/2)'), findsOneWidget);

    await tester.tap(find.text('Anna'));
    await tester.pumpAndSettle();
    await enter(tester, [30, 4]);
    expect(find.text('−4'), findsOneWidget);
    expect(find.text('26'), findsOneWidget);

    final session = (await tester.runAsync(GameStateStorage.load))!;
    expect(session.game, game);
    expect(resumeScreen(session), isA<CustomGameScreen>());

    await tester.tap(find.text('Ben'));
    await tester.pumpAndSettle();
    await enter(tester, [20, 0]);
    await tester.tap(find.text('Finish game'));
    await tester.pumpAndSettle();
    expect(find.text('Anna wins! · 26'), findsOneWidget);

    final saved = (await tester.runAsync(() => StatsStorage.load(game)))!;
    expect(saved.single.categories, ['Birds', 'Food']);
    expect(saved.single.players.first.scores, [30, -4]);
  });

  testWidgets('the editor creates a game counted at the end', (tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    EditorResult? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await Navigator.of(context).push<EditorResult>(
            MaterialPageRoute(builder: (_) => const CustomGameEditor()),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Give the game a name'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Wingspan');
    await tester.tap(find.text('Count at the end'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Category 1'), 'Birds');
    await tester.enterText(find.widgetWithText(TextField, 'Category 2'), 'Eggs');
    await tester.tap(find.text('Points in one category'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the category that breaks a tie'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Eggs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create game'));
    await tester.pumpAndSettle();

    final game = result!.saved!;
    expect(game.name, 'Wingspan');
    expect(game.rules!.categories.map((c) => c.name), ['Birds', 'Eggs']);
    expect(game.rules!.categoryById(game.rules!.tieBreaker.categoryId)?.name, 'Eggs');
    expect(GameType.values, contains(game));
  });

  testWidgets('small phones: six players, the pad and the editor fit', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final six = [for (var i = 0; i < 6; i++) Player(id: '$i', name: 'Player with a long name $i')];
    for (final mode in ScoringMode.values) {
      final game = GameType.custom(
        id: 'custom:$mode',
        name: 'A game with a rather long name',
        emoji: '🎲',
        color: Colors.red,
        lowestWins: false,
        rules: CustomRules(
          mode: mode,
          allowNegative: true,
          categories: [for (var i = 0; i < 12; i++) Category(id: '$i', name: 'Category number $i')],
        ),
      );
      await tester.pumpWidget(MaterialApp(home: CustomGameScreen(gameType: game, initialPlayers: six)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Player with a long name 0'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(inPad(find.text('±')));
      await tester.tap(inPad(find.text('7')));
      await tester.pumpAndSettle();
      expect(inPad(find.text('−7')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
    await tester.pumpWidget(const MaterialApp(home: CustomGameEditor()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Count at the end'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Count at the end'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Enter one more number'), 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter one more number'));
    await tester.pumpAndSettle();
  });

  testWidgets('the picker lists custom games and returns the edited version', (tester) async {
    const game = GameType.custom(
      id: 'custom:p',
      name: 'Rummy',
      emoji: '🃏',
      color: Colors.blue,
      lowestWins: false,
      rules: CustomRules(mode: ScoringMode.rounds),
    );
    GameType.userGames = [game];
    GameType? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => GamePickerButton(
            game: picked ?? game,
            onChanged: (g) => setState(() => picked = g),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.text('Create your own game'), findsOneWidget);
    expect(find.text('Forest Shuffle'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit Rummy'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Gin Rummy');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Gin Rummy'), findsOneWidget);

    // Dismissed without picking: the edited version still comes back.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(picked?.name, 'Gin Rummy');
  });
}
