import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';
import '../../models/player.dart';
import '../../screens/start_screen.dart';
import '../../screens/stats_screen.dart';
import '../../stats/game_record.dart';
import '../../stats/stats_calculator.dart';
import '../../stats/stats_storage.dart';
import '../../utils/game_state_storage.dart';
import '../../widgets/game_ui.dart';
import '../game_type.dart';
import 'odin_saved_game.dart';
import 'odin_stats.dart';

class OdinGameScreen extends StatefulWidget {
  final List<Player>? initialPlayers;

  /// A game restored after the app was closed; takes precedence over [initialPlayers].
  final SavedGame? savedGame;

  const OdinGameScreen({super.key, this.initialPlayers, this.savedGame});

  @override
  State<OdinGameScreen> createState() => _OdinGameScreenState();
}

/// Everything needed to put a removed player back.
class _RemovalBackup {
  final List<Player> players;
  final List<Player> leftPlayers;
  final Map<String, int?> currentRoundScores;
  final int startPlayerIndex;
  final List<RoundSnapshot> roundHistory;

  _RemovalBackup({
    required this.players,
    required this.leftPlayers,
    required this.currentRoundScores,
    required this.startPlayerIndex,
    required this.roundHistory,
  });
}

class _OdinGameScreenState extends State<OdinGameScreen> {
  static const int _winScoreLimit = 15;

  List<Player> players = [];
  // Players removed mid-game; kept for statistics only (DNF).
  List<Player> leftPlayers = [];
  // Players removed on the game-over screen; dropped on the next game.
  final Set<String> leavingIds = {};
  Map<String, int?> currentRoundScores = {};
  bool gameEnded = false;
  int currentRound = 1;
  int startPlayerIndex = 0;
  late ConfettiController _confettiController;
  late ConfettiController _rocketController;

  // Round history tracking for undo functionality
  List<RoundSnapshot> roundHistory = [];

  List<Award> awards = [];
  // Set when leaving for the start screen, so the game is no longer resumed.
  bool _discarded = false;
  Map<String, int> streaks = {};

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    _rocketController = ConfettiController(duration: const Duration(seconds: 3));
    final saved = widget.savedGame;
    if (saved != null) {
      players = List.of(saved.players);
      leftPlayers = List.of(saved.leftPlayers);
      leavingIds.addAll(saved.leavingIds);
      currentRoundScores = Map.of(saved.currentRoundScores);
      gameEnded = saved.gameEnded;
      currentRound = saved.currentRound;
      startPlayerIndex = saved.startPlayerIndex;
      roundHistory = List.of(saved.roundHistory);
      if (gameEnded) awards = OdinStats.awards(_buildRecord());
    } else if (widget.initialPlayers != null) {
      players = List.from(widget.initialPlayers!);
      currentRoundScores = {for (var p in players) p.id: null};
      // Randomly select first start player
      startPlayerIndex = DateTime.now().millisecondsSinceEpoch % players.length;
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
      GameType.odin,
      SavedGame(
        players: players,
        leftPlayers: leftPlayers,
        leavingIds: leavingIds,
        currentRoundScores: currentRoundScores,
        gameEnded: gameEnded,
        currentRound: currentRound,
        startPlayerIndex: startPlayerIndex,
        roundHistory: roundHistory,
      ).toJson(),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _rocketController.dispose();
    super.dispose();
  }

  Future<void> _loadStreaks() async {
    final games = await StatsStorage.load(GameType.odin);
    if (!mounted) return;
    setState(() {
      streaks = StatsCalculator.currentStreaks(games);
    });
  }

  void _setCurrentScore(String playerId, int score) {
    setState(() {
      currentRoundScores[playerId] = score;
    });
  }

  bool _canProceedToNextRound() {
    if (players.isEmpty) return false;
    return currentRoundScores.values.every((score) => score != null);
  }

  void _nextRound() {
    if (!_canProceedToNextRound()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter scores for all players'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      // Save current round to history before proceeding
      roundHistory.add(RoundSnapshot(
        scores: {for (final p in players) p.id: currentRoundScores[p.id] ?? 0},
        startPlayerIndex: startPlayerIndex,
        roundNumber: currentRound,
      ));

      // Add scores to each player
      for (var i = 0; i < players.length; i++) {
        final score = currentRoundScores[players[i].id];
        if (score != null) {
          players[i] = players[i].addScore(score);
        }
      }

      // Clear current round scores
      currentRoundScores = {for (var p in players) p.id: null};

      // Check if game ended
      _checkGameEnd();

      // Increment round if game hasn't ended
      if (!gameEnded) {
        currentRound++;
        // Move to next player as start player
        startPlayerIndex = (startPlayerIndex + 1) % players.length;
      }
    });
  }

  void _checkGameEnd() {
    if (players.isEmpty) {
      gameEnded = false;
      return;
    }

    bool wasEnded = gameEnded;
    gameEnded = players.any((player) => player.totalScore >= _winScoreLimit);

    // Trigger celebration and save stats when game just ended
    if (!wasEnded && gameEnded) {
      final record = _buildRecord();
      awards = OdinStats.awards(record);
      StatsStorage.saveGame(record).then((_) => _loadStreaks());

      final celebrateRocket = _getWinners().any((w) {
        final name = w.name.toUpperCase();
        return name == 'KASIA' || name == 'K';
      });
      if (celebrateRocket) {
        _rocketController.play();
      } else {
        _confettiController.play();
      }
    }
  }

  GameRecord _buildRecord() {
    PlayerResult toResult(Player p, bool dnf) => PlayerResult(name: p.name, scores: List.of(p.scores), dnf: dnf);
    return GameRecord(
      game: GameType.odin,
      playedAt: DateTime.now(),
      players: [
        ...players.map((p) => toResult(p, false)),
        ...leftPlayers.where((p) => p.scores.isNotEmpty).map((p) => toResult(p, true)),
      ],
    );
  }

  /// Lowest score wins; ties share the win.
  List<Player> _getWinners() {
    if (!gameEnded || players.isEmpty) return [];
    final best = players.map((p) => p.totalScore).reduce((a, b) => a < b ? a : b);
    return players.where((p) => p.totalScore == best).toList();
  }

  /// Seats ordered by score, lowest first, then by name. The players keep
  /// their seats (and colours) for the next game.
  List<int> get _seatsByScore => List.generate(players.length, (i) => i)
    ..sort((a, b) {
      final byScore = players[a].totalScore.compareTo(players[b].totalScore);
      if (byScore != 0) return byScore;
      return players[a].name.toLowerCase().compareTo(players[b].name.toLowerCase());
    });

  bool get _hasProgress => !gameEnded && (currentRound > 1 || currentRoundScores.values.any((s) => s != null));

  Future<void> _newGame() async {
    if (_hasProgress) {
      final ok = await _confirm(
        title: 'Start a new game?',
        message: 'The unfinished game will be discarded and not saved to the statistics.',
        confirmLabel: 'New game',
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() {
      players = players.where((p) => !leavingIds.contains(p.id)).map((player) => player.resetScores()).toList();
      leftPlayers = [];
      leavingIds.clear();
      currentRoundScores = {for (var p in players) p.id: null};
      gameEnded = false;
      awards = [];
      currentRound = 1;
      roundHistory.clear(); // Clear round history for new game
      // Move to next player as start player for new game
      startPlayerIndex = (startPlayerIndex + 1) % players.length;
    });
  }

  // ------------------------------------------------------------ navigation

  Future<void> _changePlayers({bool skipConfirm = false}) async {
    if (_hasProgress && !skipConfirm) {
      final ok = await _confirm(
        title: 'Change players?',
        message: 'The unfinished game will be discarded and not saved to the statistics.',
        confirmLabel: 'Change players',
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    _discarded = true;
    GameStateStorage.clear();
    final keep = [
      for (final p in players)
        if (!leavingIds.contains(p.id)) p.resetScores(),
    ];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => StartScreen(initialPlayers: keep, game: GameType.odin),
      ),
    );
  }

  void _openStats() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const StatsScreen(game: GameType.odin)),
    );
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) =>
      confirmAction(context, title: title, message: message, confirmLabel: confirmLabel);

  // ------------------------------------------------------- player removal

  Future<void> _onPlayerLongPress(Player player) async {
    // On the game-over screen a long-press on a leaving player brings them back.
    if (gameEnded && leavingIds.contains(player.id)) {
      setState(() => leavingIds.remove(player.id));
      return;
    }

    final remaining = players.where((p) => !leavingIds.contains(p.id)).length - 1;
    if (remaining < 2) {
      final ok = await _confirm(
        title: 'Not enough players',
        message: 'Only $remaining player${remaining == 1 ? '' : 's'} would be left. '
            'End this game and go back to the start screen?',
        confirmLabel: 'End game',
      );
      if (ok == true) _changePlayers(skipConfirm: true);
      return;
    }

    final ok = await _confirm(
      title: 'Remove ${player.name}?',
      message: gameEnded
          ? '${player.name} will be left out of the next game.'
          : '${player.name} leaves the game. Earlier rounds can no longer be undone.',
      confirmLabel: 'Remove',
    );
    if (ok == true) _removePlayer(player);
  }

  void _removePlayer(Player player) {
    if (gameEnded) {
      setState(() => leavingIds.add(player.id));
      return;
    }

    final backup = _RemovalBackup(
      players: List.of(players),
      leftPlayers: List.of(leftPlayers),
      currentRoundScores: Map.of(currentRoundScores),
      startPlayerIndex: startPlayerIndex,
      roundHistory: List.of(roundHistory),
    );

    setState(() {
      final index = players.indexWhere((p) => p.id == player.id);
      if (index == -1) return;
      players.removeAt(index);
      leftPlayers.add(player);
      currentRoundScores.remove(player.id);
      roundHistory.clear(); // Undo can't go back past a removal.
      if (index < startPlayerIndex) startPlayerIndex--;
      startPlayerIndex %= players.length; // Star moves to the next player.
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${player.name} removed'),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              setState(() {
                players = backup.players;
                leftPlayers = backup.leftPlayers;
                currentRoundScores = backup.currentRoundScores;
                startPlayerIndex = backup.startPlayerIndex;
                roundHistory = backup.roundHistory;
              });
            },
          ),
        ),
      );
  }

  // ------------------------------------------------------------------ undo

  void _undoLastRound() {
    if (roundHistory.isEmpty) return;

    final lastRoundSnapshot = roundHistory.last;

    confirmAction(
      context,
      title: 'Undo round ${lastRoundSnapshot.roundNumber}?',
      message: '',
      confirmLabel: 'Undo round',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in players)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${p.name}: −${lastRoundSnapshot.scores[p.id] ?? 0} '
                '(${p.totalScore} → ${p.totalScore - (lastRoundSnapshot.scores[p.id] ?? 0)})',
                style: TextStyle(color: Colors.orange.shade300, fontSize: 15),
              ),
            ),
          const SizedBox(height: 10),
          const Text('You can enter the correct scores for this round again.'),
        ],
      ),
    ).then((ok) {
      if (ok == true) _performUndo();
    });
  }

  void _performUndo() {
    setState(() {
      // Get last round's snapshot
      RoundSnapshot lastRoundSnapshot = roundHistory.removeLast();

      // Subtract scores from player totals
      for (int i = 0; i < players.length; i++) {
        players[i] = players[i].copyWith(
          scores: [...players[i].scores]..removeLast(),
        );
      }

      // Restore last round's scores to currentRoundScores
      for (final p in players) {
        currentRoundScores[p.id] = lastRoundSnapshot.scores[p.id];
      }

      // Restore start player index
      startPlayerIndex = lastRoundSnapshot.startPlayerIndex;

      // Decrement round
      currentRound = lastRoundSnapshot.roundNumber;

      // Reset game end status and recheck
      gameEnded = false;
      _checkGameEnd();
    });
  }

  // ----------------------------------------------------------- score input

  void _showScoreInput(Player player) {
    final currentScore = currentRoundScores[player.id];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text(
            currentScore != null ? 'Edit score for ${player.name}' : 'Score for ${player.name}',
            style: const TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: 200,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Show current score indicator at top
                if (currentScore != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Current: $currentScore',
                      style: TextStyle(
                        color: Colors.orange.shade300,
                        fontSize: 16,
                      ),
                    ),
                  ),
                // 0 on top
                _buildScoreButton(0, player.id, currentScore),
                const SizedBox(height: 12),
                // 1-9 in 3x3 grid (3 rows)
                _buildNumberRow([1, 2, 3], player.id, currentScore),
                const SizedBox(height: 8),
                _buildNumberRow([4, 5, 6], player.id, currentScore),
                const SizedBox(height: 8),
                _buildNumberRow([7, 8, 9], player.id, currentScore),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white70,
              ),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildScoreButton(int score, String playerId, int? currentScore) {
    final isCurrentScore = score == currentScore;

    return SizedBox(
      width: 200,
      height: 60,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isCurrentScore
              ? Colors.orange.shade700 // Highlight current score
              : Colors.deepPurple,
          foregroundColor: Colors.white,
          textStyle: Theme.of(context).textTheme.headlineMedium!.copyWith(fontSize: 32, fontWeight: FontWeight.bold),
        ),
        onPressed: () {
          Navigator.pop(context);
          _setCurrentScore(playerId, score);
        },
        child: Text('$score'),
      ),
    );
  }

  Widget _buildNumberRow(List<int> numbers, String playerId, int? currentScore) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: numbers.map((number) {
        final isCurrentScore = number == currentScore;

        return SizedBox(
          width: 60,
          height: 60,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isCurrentScore
                  ? Colors.orange.shade700 // Highlight current score
                  : Colors.deepPurple,
              foregroundColor: Colors.white,
              padding: EdgeInsets.zero,
              textStyle:
                  Theme.of(context).textTheme.headlineMedium!.copyWith(fontSize: 32, fontWeight: FontWeight.bold),
            ),
            onPressed: () {
              Navigator.pop(context);
              _setCurrentScore(playerId, number);
            },
            child: Text('$number'),
          ),
        );
      }).toList(),
    );
  }

  // ----------------------------------------------------------------- build

  AppBar _buildAppBar() {
    final canUndo = !gameEnded && roundHistory.isNotEmpty;
    return gameAppBar(
      title: 'Odin',
      status: gameEnded ? 'Game over' : 'Round $currentRound · ends at $_winScoreLimit',
      actions: [
        if (canUndo)
          IconButton(
            icon: const Icon(Icons.undo),
            onPressed: _undoLastRound,
            tooltip: 'Undo round ${currentRound - 1}',
          ),
        GameMenu(onNewGame: _newGame, onNewPlayers: _changePlayers, onStats: _openStats),
      ],
    );
  }

  Widget _buildResults() {
    final seats = _seatsByScore;
    final totals = [for (final i in seats) players[i].totalScore];
    final ranks = ranksOf(totals, lowestWins: true);
    final winnerIds = _getWinners().map((w) => w.id).toSet();
    return GameResults(
      players: players,
      awards: awards,
      onLongPress: (e) => _onPlayerLongPress(players[e.seat]),
      entries: [
        for (var k = 0; k < seats.length; k++)
          ResultEntry(
            seat: seats[k],
            total: totals[k],
            rank: ranks[k],
            winner: winnerIds.contains(players[seats[k]].id),
            overLimit: totals[k] >= _winScoreLimit,
            leaving: leavingIds.contains(players[seats[k]].id),
          ),
      ],
    );
  }

  Widget _buildPlayerList() {
    return ScoreCardList(count: players.length, itemBuilder: (context, i, height) => _buildPlayerCard(i, height));
  }

  Widget _buildPlayerCard(int seat, double height) {
    final player = players[seat];
    return PlayerScoreCard(
      players: players,
      seat: seat,
      height: height,
      total: player.totalScore,
      overLimit: player.totalScore >= _winScoreLimit,
      startPlayer: seat == startPlayerIndex,
      streak: streaks[nameKey(player.name)] ?? 0,
      round: RoundScore(currentRoundScores[player.id]),
      onTap: () => _showScoreInput(player),
      onLongPress: () => _onPlayerLongPress(player),
    );
  }

  @override
  Widget build(BuildContext context) {
    final winners = _getWinners();

    return Stack(
      children: [
        Scaffold(
          appBar: _buildAppBar(),
          body: players.isEmpty
              ? const Center(
                  child: Text(
                    'No players',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                )
              : GameBody(
                  child: Column(
                    children: [
                      if (gameEnded && winners.isNotEmpty)
                        WinnerBanner(names: [for (final w in winners) w.name], total: winners.first.totalScore),
                      Expanded(child: gameEnded ? _buildResults() : _buildPlayerList()),
                      if (gameEnded) ...[
                        GameOverActions(
                          color: GameType.odin.color,
                          onStats: _openStats,
                          onNewPlayers: _changePlayers,
                          onPlayAgain: _newGame,
                        ),
                      ] else ...[
                        GameActionBar(children: [
                          PrimaryActionButton(
                            label: _canProceedToNextRound() ? 'Next round' : 'Enter all scores to continue',
                            onPressed: _canProceedToNextRound() ? _nextRound : null,
                            color: GameType.odin.color,
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
        ),
        // Confetti for regular winners
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confettiController,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            colors: const [
              Colors.green,
              Colors.blue,
              Colors.pink,
              Colors.orange,
              Colors.purple,
            ],
          ),
        ),
        // Rockets for Kasia/K
        Align(
          alignment: Alignment.bottomCenter,
          child: ConfettiWidget(
            confettiController: _rocketController,
            blastDirection: -3.14 / 2, // Up
            emissionFrequency: 0.05,
            numberOfParticles: 20,
            maxBlastForce: 100,
            minBlastForce: 80,
            gravity: 0.1,
            shouldLoop: false,
            colors: const [
              Colors.red,
              Colors.orange,
              Colors.yellow,
            ],
            createParticlePath: (size) {
              // Create rocket shape
              final path = Path();
              path.addOval(Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: size.width / 2));
              return path;
            },
          ),
        ),
      ],
    );
  }
}
