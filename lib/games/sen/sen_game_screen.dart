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
import '../custom/score_pad.dart';
import '../game_type.dart';
import 'sen_game.dart';
import 'sen_stats.dart';

export 'sen_game.dart' show SenGame;

/// Sen score sheet: one card per player with the ravens of this round and
/// the total. The alarm button marks who said "Wake up!".
class SenGameScreen extends StatefulWidget {
  final List<Player>? initialPlayers;

  /// A game restored after the app was closed; takes precedence over [initialPlayers].
  final SenGame? savedGame;

  const SenGameScreen({super.key, this.initialPlayers, this.savedGame})
      : assert(savedGame != null || initialPlayers != null);

  @override
  State<SenGameScreen> createState() => _SenGameScreenState();
}

class _SenGameScreenState extends State<SenGameScreen> {
  static final Color _color = GameType.sen.color;

  late SenGame g = widget.savedGame ?? SenGame(widget.initialPlayers!);
  List<Award> awards = [];
  Map<String, int> streaks = {};
  // Set when leaving for the start screen, so the game is no longer resumed.
  bool _discarded = false;
  late final ConfettiController _confetti = ConfettiController(duration: const Duration(seconds: 3));

  List<Player> get players => g.players;

  @override
  void initState() {
    super.initState();
    if (g.finished) awards = SenStats.awards(g);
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
    GameStateStorage.save(GameType.sen, g.toJson());
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _loadStreaks() async {
    final games = await StatsStorage.load(GameType.sen);
    if (!mounted) return;
    setState(() => streaks = StatsCalculator.currentStreaks(games));
  }

  // --------------------------------------------------------------- actions

  /// Enters ravens, starting with [player] and going on through the others.
  Future<void> _enterRavens(Player player) async {
    final start = players.indexOf(player);
    final values = await showScorePad(
      context,
      fields: [
        for (final p in players)
          ScorePadField(
            p.name,
            subtitle: 'Ravens in round ${g.roundNumber}${g.wakeUp == p.id ? ' · said "Wake up!"' : ''}',
            initial: g.ravens[p.id],
          ),
      ],
      start: start,
      color: _color,
      wrap: true,
    );
    if (values == null || !mounted) return;
    setState(() {
      for (var i = 0; i < players.length; i++) {
        if (values[i] != null) g.ravens[players[i].id] = values[i];
      }
    });
  }

  Future<void> _nextRound() async {
    if (g.wakeUp == null) {
      final ok = await _confirm(
        title: 'Nobody said "Wake up!"?',
        message: 'Then the draw pile ran out, and everyone scores their ravens. '
            'To mark who said "Wake up!", tap the alarm next to their name.',
        confirmLabel: 'Pile ran out',
        destructive: false,
      );
      if (ok != true || !mounted) return;
    }
    setState(g.finishRound);
    if (!g.finished) return;
    final record = g.record();
    setState(() => awards = SenStats.awards(g));
    StatsStorage.saveGame(record).then((_) => _loadStreaks());
    _confetti.play();
  }

  Future<void> _undoRound() async {
    final ok = await _confirm(
      title: 'Undo round ${g.rounds.length}?',
      message: 'Its ravens are put back, so you can correct them.',
      confirmLabel: 'Undo round',
    );
    if (ok == true) setState(g.undoRound);
  }

  Future<void> _newGame() async {
    if (!g.finished && (g.rounds.isNotEmpty || g.hasInput)) {
      final ok = await _confirm(
        title: 'Start a new game?',
        message: 'The unfinished game will be discarded and not saved to the statistics.',
        confirmLabel: 'New game',
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() {
      g = g.newGame();
      awards = [];
    });
  }

  Future<void> _changePlayers() async {
    if (!g.finished && (g.rounds.isNotEmpty || g.hasInput)) {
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
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => StartScreen(initialPlayers: players, game: GameType.sen)),
    );
  }

  void _openStats() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen(game: GameType.sen)));
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = true,
  }) =>
      confirmAction(
        context,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        destructive: destructive,
        color: _color,
      );

  void _showRounds() {
    showRoundsTable(
      context,
      players: players,
      roundCount: () => g.rounds.length,
      cell: (r, seat) => _roundCell(g.rounds[r], players[seat].id),
      total: (seat) => g.total(players[seat].id),
    );
  }

  Widget _roundCell(SenRound r, String playerId) {
    final score = r.scores[playerId] ?? 0;
    if (r.wakeUp != playerId) return Text('$score');
    final color = switch (r.wakeUpResult) {
      WakeUpResult.success => Colors.lightGreenAccent,
      WakeUpResult.penalty => Colors.redAccent,
      _ => Colors.white,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.alarm, size: 15, color: color),
        const SizedBox(width: 2),
        Text('$score', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ],
    );
  }

  // ----------------------------------------------------------------- build

  AppBar _buildAppBar() {
    final canUndo = !g.finished && g.rounds.isNotEmpty;
    return gameAppBar(
      title: 'Sen',
      status: g.finished ? 'Game over' : 'Round ${g.roundNumber} · ends at ${SenRules.target}',
      actions: [
        if (canUndo)
          IconButton(icon: const Icon(Icons.undo), onPressed: _undoRound, tooltip: 'Undo round ${g.rounds.length}'),
        if (g.rounds.isNotEmpty)
          IconButton(icon: const Icon(Icons.table_rows_outlined), onPressed: _showRounds, tooltip: 'All rounds'),
        GameMenu(onNewGame: _newGame, onNewPlayers: _changePlayers, onStats: _openStats),
      ],
    );
  }

  Widget _buildResults() {
    final ranked = g.ranked;
    final totals = [for (final p in ranked) g.total(p.id)];
    final ranks = ranksOf(totals, lowestWins: true);
    final winnerIds = g.winners.map((w) => w.id).toSet();
    return GameResults(
      players: players,
      awards: awards,
      entries: [
        for (var i = 0; i < ranked.length; i++)
          ResultEntry(
            seat: players.indexOf(ranked[i]),
            total: totals[i],
            rank: ranks[i],
            winner: winnerIds.contains(ranked[i].id),
            overLimit: totals[i] >= SenRules.target,
          ),
      ],
    );
  }

  Widget _buildPlayerList() {
    return ScoreCardList(count: players.length, itemBuilder: (context, i, height) => _buildPlayerCard(i, height));
  }

  Widget _buildPlayerCard(int seat, double height) {
    final player = players[seat];
    final ravens = g.ravens[player.id];
    final isWakeUp = g.wakeUp == player.id;
    final preview = g.preview;

    // This round's points: the ravens, or with the wake-up rule applied once
    // everyone is entered.
    Widget round = RoundScore(ravens);
    if (ravens != null && preview != null && isWakeUp) {
      final (color, note) = switch (SenRules.wakeUpResult(_entered, player.id)) {
        WakeUpResult.success => (Colors.lightGreenAccent, 'fewest!'),
        WakeUpResult.penalty => (Colors.redAccent, '$ravens + ${SenRules.penalty}'),
        _ => (Colors.white70, 'tied'),
      };
      round = RoundScore(preview[player.id], color: color, note: note);
    }

    return PlayerScoreCard(
      players: players,
      seat: seat,
      height: height,
      total: g.total(player.id),
      overLimit: g.total(player.id) >= SenRules.target,
      highlight: isWakeUp ? Colors.indigo.shade900 : null,
      streak: streaks[nameKey(player.name)] ?? 0,
      round: round,
      action: _WakeUpButton(
        selected: isWakeUp,
        name: player.name,
        onPressed: () => setState(() => g.toggleWakeUp(player.id)),
      ),
      onTap: () => _enterRavens(player),
    );
  }

  /// This round's ravens; only used once everyone is entered.
  Map<String, int> get _entered => {for (final e in g.ravens.entries) e.key: e.value ?? 0};

  Widget _buildFooter() {
    if (g.finished) {
      return GameOverActions(color: _color, onStats: _openStats, onNewPlayers: _changePlayers, onPlayAgain: _newGame);
    }
    return GameActionBar(children: [
      PrimaryActionButton(
        label: g.allEntered ? 'Next round' : 'Enter everyone\'s ravens to continue',
        onPressed: g.allEntered ? _nextRound : null,
        color: _color,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final winners = g.winners;
    return Stack(
      children: [
        Scaffold(
          appBar: _buildAppBar(),
          body: GameBody(
            child: Column(
              children: [
                if (winners.isNotEmpty)
                  WinnerBanner(names: [for (final w in winners) w.name], total: g.total(winners.first.id)),
                Expanded(child: g.finished ? _buildResults() : _buildPlayerList()),
                _buildFooter(),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            colors: const [Colors.indigo, Colors.blue, Colors.purple, Colors.amber, Colors.white],
          ),
        ),
      ],
    );
  }
}

/// Marks the player who said "Wake up!".
class _WakeUpButton extends StatelessWidget {
  final bool selected;
  final String name;
  final VoidCallback onPressed;

  const _WakeUpButton({required this.selected, required this.name, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: selected ? '$name said "Wake up!"' : '$name says "Wake up!"',
      child: Material(
        color: selected ? Colors.amber.shade700 : Colors.white10,
        shape: CircleBorder(side: BorderSide(color: selected ? Colors.white : Colors.transparent, width: 2)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              selected ? Icons.alarm_on : Icons.alarm,
              size: 22,
              color: selected ? Colors.white : Colors.white60,
            ),
          ),
        ),
      ),
    );
  }
}
