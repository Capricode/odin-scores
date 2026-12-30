import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../../models/player.dart';
import '../../screens/start_screen.dart';
import '../../screens/stats_screen.dart';
import '../../stats/game_record.dart';
import '../../stats/stats_calculator.dart';
import '../../stats/stats_storage.dart';
import '../../utils/game_state_storage.dart';
import '../../widgets/game_ui.dart';
import '../game_type.dart';
import 'card_names.dart';
import 'engine/forest_shuffle_engine.dart';
import 'forest_editor_screen.dart';
import 'forest_shuffle_game.dart';
import 'forest_shuffle_stats.dart';

export 'forest_shuffle_game.dart' show ForestShuffleSavedGame;

/// Forest Shuffle is scored once, at the end: every player enters their
/// forest (photo + corrections), then the game is finished and saved.
class ForestShuffleScreen extends StatefulWidget {
  final List<Player>? initialPlayers;

  /// A game restored after the app was closed; takes precedence over [initialPlayers].
  final ForestShuffleSavedGame? savedGame;

  const ForestShuffleScreen({super.key, this.initialPlayers, this.savedGame});

  @override
  State<ForestShuffleScreen> createState() => _ForestShuffleScreenState();
}

class _ForestShuffleScreenState extends State<ForestShuffleScreen> {
  List<Player> players = [];
  Map<String, ForestEntry> forests = {};
  bool finished = false;
  DateTime? finishedAt;
  Map<String, int> streaks = {};
  // Set when leaving for the start screen, so the game is no longer resumed.
  bool _discarded = false;
  late final ConfettiController _confettiController =
      ConfettiController(duration: const Duration(seconds: 3));

  @override
  void initState() {
    super.initState();
    final saved = widget.savedGame;
    if (saved != null) {
      players = List.of(saved.players);
      forests = Map.of(saved.forests);
      finished = saved.finished;
      finishedAt = saved.finishedAt;
    } else if (widget.initialPlayers != null) {
      players = List.of(widget.initialPlayers!);
    }
    _loadStreaks();
    _persist();
  }

  /// Every state change is saved so the game survives an app crash or reload.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _persist();
  }

  void _persist() {
    if (_discarded || players.isEmpty) return;
    GameStateStorage.save(
      GameType.forestShuffle,
      ForestShuffleSavedGame(
        players: players,
        forests: forests,
        finished: finished,
        finishedAt: finishedAt,
      ).toJson(),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _loadStreaks() async {
    final games = await StatsStorage.load(GameType.forestShuffle);
    if (!mounted) return;
    setState(() => streaks = StatsCalculator.currentStreaks(games));
  }

  Map<String, ForestScore> get _scores => scorePlayers(players, forests);

  bool get _allEntered => players.every((p) => forests.containsKey(p.id));

  /// Highest total wins; ties share the win.
  List<Player> _winners(Map<String, ForestScore> scores) {
    if (players.isEmpty) return [];
    final best = players.map((p) => scores[p.id]!.total).reduce((a, b) => a > b ? a : b);
    return players.where((p) => scores[p.id]!.total == best).toList();
  }

  // --------------------------------------------------------------- actions

  /// Returns true when the forest was changed.
  Future<bool> _editForest(Player player) async {
    final others = [
      for (final p in players)
        if (p.id != player.id)
          PlayerForest(
            name: p.name,
            cards: forests[p.id]?.cards ?? const [],
            caveCount: forests[p.id]?.caveCount ?? 0,
          ),
    ];
    final entry = await Navigator.of(context).push<ForestEntry>(
      MaterialPageRoute(
        builder: (_) => ForestEditorScreen(
          playerName: player.name,
          initial: forests[player.id] ?? const ForestEntry(),
          otherForests: others,
          showScore: finished,
        ),
      ),
    );
    if (entry == null || !mounted) return false;
    setState(() => forests[player.id] = entry);
    return true;
  }

  void _finish() {
    setState(() {
      finished = true;
      finishedAt = DateTime.now();
      _sortByScore();
    });
    StatsStorage.saveGame(_record()).then((_) => _loadStreaks());
    _confettiController.play();
  }

  /// Fixes a forest after the game was finished; the saved game in the
  /// statistics is replaced.
  Future<void> _correctForest(Player player) async {
    if (!await _editForest(player) || !mounted) return;
    setState(_sortByScore);
    StatsStorage.replaceGame(_record()).then((_) => _loadStreaks());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Scores corrected, statistics updated')),
    );
  }

  void _sortByScore() {
    final scores = _scores;
    players.sort((a, b) {
      final byScore = scores[b.id]!.total.compareTo(scores[a.id]!.total);
      return byScore != 0 ? byScore : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  GameRecord _record() {
    final scores = _scores;
    return GameRecord(
      game: GameType.forestShuffle,
      // Games finished before corrections existed have no time; the record
      // is then added rather than replaced.
      playedAt: finishedAt ?? DateTime.now(),
      players: [
        for (final p in players) PlayerResult(name: p.name, scores: _categoryScores(scores[p.id]!)),
      ],
    );
  }

  /// In [ForestShuffleStats.categories] order; adds up to the total.
  static List<int> _categoryScores(ForestScore s) => [s.trees, s.top, s.bottom, s.side, s.cave];

  Future<void> _newGame() async {
    if (!finished && forests.isNotEmpty) {
      final ok = await _confirm(
        title: 'Start a new game?',
        message: 'The forests entered so far will be discarded and not saved to the statistics.',
        confirmLabel: 'New game',
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() {
      forests = {};
      finished = false;
      finishedAt = null;
    });
  }

  Future<void> _changePlayers() async {
    if (!finished && forests.isNotEmpty) {
      final ok = await _confirm(
        title: 'Change players?',
        message: 'The forests entered so far will be discarded and not saved to the statistics.',
        confirmLabel: 'Change players',
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    _discarded = true;
    GameStateStorage.clear();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => StartScreen(initialPlayers: players, game: GameType.forestShuffle),
      ),
    );
  }

  void _openStats() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const StatsScreen(game: GameType.forestShuffle)),
    );
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) =>
      confirmAction(context, title: title, message: message, confirmLabel: confirmLabel);

  // ----------------------------------------------------------------- build

  AppBar _buildAppBar() {
    final entered = players.where((p) => forests.containsKey(p.id)).length;
    return gameAppBar(
      title: 'Forest Shuffle',
      status: finished ? 'Game over' : '$entered/${players.length} forests entered',
      actions: [GameMenu(onNewGame: _newGame, onNewPlayers: _changePlayers, onStats: _openStats)],
    );
  }

  Widget _buildResults(Map<String, ForestScore> scores, Set<String> winnerIds) {
    final seats = [for (var i = 0; i < players.length; i++) i]
      ..sort((a, b) => scores[players[b].id]!.total.compareTo(scores[players[a].id]!.total));
    final totals = [for (final i in seats) scores[players[i].id]!.total];
    final ranks = ranksOf(totals, lowestWins: false);
    return GameResults(
      players: players,
      onTap: (e) => _showBreakdown(players[e.seat], scores[players[e.seat].id]!),
      entries: [
        for (var k = 0; k < seats.length; k++)
          () {
            final score = scores[players[seats[k]].id]!;
            return ResultEntry(
              seat: seats[k],
              total: totals[k],
              rank: ranks[k],
              winner: winnerIds.contains(players[seats[k]].id),
              detail: '🌳 ${score.trees}  🐦 ${score.top}  🍄 ${score.bottom}  🦊 ${score.side}  🕳️ ${score.cave}',
            );
          }(),
      ],
    );
  }

  Widget _buildPlayerCard(int index) {
    final player = players[index];
    final entry = forests[player.id];
    final streak = streaks[nameKey(player.name)] ?? 0;

    final subtitle = entry == null
        ? 'Tap to scan the forest'
        : '${entry.cards.length} cards · ${entry.caveCount} in the cave';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _editForest(player),
        child: Container(
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white12))),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              PlayerAvatar(players: players, seat: index, radius: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${player.name}${streak >= 2 ? '  🔥$streak' : ''}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: entry == null ? Colors.orange.shade300 : Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),
              // Scores stay hidden until the game is finished.
              if (entry != null)
                const Icon(Icons.check_circle, color: Colors.lightGreen, size: 32)
              else
                const Icon(Icons.photo_camera, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }

  void _showBreakdown(Player player, ForestScore score) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.grey[900],
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${player.name} · ${score.total} points',
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _correctForest(player);
                    },
                    icon: const Icon(Icons.edit),
                    label: const Text('Correct'),
                    style: TextButton.styleFrom(foregroundColor: Colors.lightGreenAccent),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final (label, points) in [
                ('🌳 Trees and shrubs', score.trees),
                ('🐦 Top${score.butterflies > 0 ? ' (butterflies ${score.butterflies})' : ''}', score.top),
                ('🍄 Bottom', score.bottom),
                ('🦊 Sides', score.side),
                ('🕳️ Cave', score.cave),
              ])
                _line(label, '$points', bold: true),
              const Divider(color: Colors.white24),
              for (final c in [...score.cards]..sort((a, b) => b.points.compareTo(a.points)))
                if (c.count > 0) _line('${c.count}× ${cardName(c.name)}', '${c.points}'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String left, String right, {bool bold = false}) {
    final style = TextStyle(
      color: Colors.white,
      fontSize: 15,
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(left, style: style)),
          Text(right, style: style),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    if (finished) {
      return GameOverActions(
        color: GameType.forestShuffle.color,
        onStats: _openStats,
        onNewPlayers: _changePlayers,
        onPlayAgain: _newGame,
      );
    }
    final entered = players.where((p) => forests.containsKey(p.id)).length;
    return GameActionBar(children: [
      PrimaryActionButton(
        label: _allEntered ? 'Finish game' : 'Enter every forest to finish ($entered/${players.length})',
        onPressed: _allEntered ? _finish : null,
        color: GameType.forestShuffle.color,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final scores = _scores;
    final winners = finished ? _winners(scores) : <Player>[];
    final winnerIds = winners.map((w) => w.id).toSet();

    return Stack(
      children: [
        Scaffold(
          appBar: _buildAppBar(),
          body: GameBody(
            child: Column(
              children: [
                if (winners.isNotEmpty)
                  WinnerBanner(names: [for (final w in winners) w.name], total: scores[winners.first.id]!.total),
                Expanded(
                  child: finished
                      ? _buildResults(scores, winnerIds)
                      : ListView(
                          children: [
                            for (var i = 0; i < players.length; i++) _buildPlayerCard(i),
                          ],
                        ),
                ),
                _buildFooter(),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confettiController,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            colors: const [Colors.green, Colors.lightGreen, Colors.brown, Colors.amber, Colors.teal],
          ),
        ),
      ],
    );
  }
}
