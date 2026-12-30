import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../../models/player.dart';
import '../../screens/start_screen.dart';
import '../../screens/stats_screen.dart';
import '../../stats/stats_storage.dart';
import '../../utils/game_state_storage.dart';
import '../../widgets/game_ui.dart';
import '../game_type.dart';
import 'custom_game.dart';
import 'score_pad.dart';

export 'custom_game.dart' show CustomGame;

/// Score sheet of a custom game. Round-based games use one card per player,
/// like Odin and Sen; games counted at the end a table with one column per
/// player and one row per category, with the totals below.
class CustomGameScreen extends StatefulWidget {
  final GameType? gameType;
  final List<Player>? initialPlayers;

  /// A game restored after the app was closed; takes precedence over
  /// [gameType] and [initialPlayers].
  final CustomGame? savedGame;

  const CustomGameScreen({super.key, this.gameType, this.initialPlayers, this.savedGame})
      : assert(savedGame != null || (gameType != null && initialPlayers != null));

  @override
  State<CustomGameScreen> createState() => _CustomGameScreenState();
}

class _CustomGameScreenState extends State<CustomGameScreen> {
  late CustomGame g = widget.savedGame ?? CustomGame(widget.gameType!, widget.initialPlayers!);
  // Set when leaving for the start screen, so the game is no longer resumed.
  bool _discarded = false;
  late final ConfettiController _confetti = ConfettiController(duration: const Duration(seconds: 3));

  GameType get game => g.game;
  CustomRules get rules => g.rules;
  List<Player> get players => g.players;

  /// The latest version of this game type; the game in progress keeps the
  /// rules it started with.
  GameType get _currentType => GameType.byId(game.id) ?? game;

  @override
  void initState() {
    super.initState();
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
    GameStateStorage.save(game, g.toJson());
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------- entering

  /// Enters this round's points, starting with [player] and going on
  /// through the others.
  Future<void> _enterRound(Player player) async {
    final values = await showScorePad(
      context,
      fields: [
        for (final p in players) ScorePadField(p.name, subtitle: 'Round ${g.roundCount + 1}', initial: g.pending[p.id]),
      ],
      start: players.indexOf(player),
      allowNegative: rules.allowNegative,
      wrap: true,
      color: game.color,
    );
    if (values == null || !mounted) return;
    setState(() {
      for (var i = 0; i < players.length; i++) {
        if (values[i] != null) g.pending[players[i].id] = values[i];
      }
    });
  }

  Future<void> _nextRound() async {
    setState(g.commitRound);
    if (g.endReached) await _finish();
  }

  Future<void> _editRoundCell(Player p, int round) async {
    final values = await showScorePad(
      context,
      fields: [ScorePadField(p.name, subtitle: 'Round ${round + 1}', initial: g.scores[p.id]![round])],
      allowNegative: rules.allowNegative,
      requireAll: true,
      color: game.color,
    );
    if (values == null || !mounted) return;
    setState(() => g.setScore(p.id, round, values.single));
    await _afterEdit();
  }

  /// Steps through the categories of [p], starting at [start] (or at the
  /// first one without a score).
  Future<void> _enterCategories(Player p, {int? start}) async {
    final s = g.scores[p.id]!;
    final first = start ?? max(0, s.indexWhere((v) => v == null));
    final values = await showScorePad(
      context,
      fields: [
        for (var i = 0; i < rules.categories.length; i++)
          ScorePadField(
            rules.categories[i].name,
            subtitle: rules.categories[i].negative ? '${p.name} · subtracted' : p.name,
            initial: s[i],
            subtract: rules.categories[i].negative,
          ),
      ],
      start: first,
      allowNegative: rules.allowNegative,
      color: game.color,
    );
    if (values == null || !mounted) return;
    setState(() {
      for (var i = 0; i < values.length; i++) {
        g.setScore(p.id, i, values[i]);
      }
    });
    await _afterEdit();
  }

  /// After a score changed: a finished game is corrected in the statistics.
  Future<void> _afterEdit() async {
    if (!g.finished) return;
    await _askTieBreak();
    if (!mounted) return;
    setState(() {});
    StatsStorage.replaceGame(g.record());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Scores corrected, statistics updated')),
    );
  }

  // -------------------------------------------------------------- finishing

  /// Asks the tied leaders for their tiebreak value. With [all], also the
  /// players that already entered one. Returns false when dismissed.
  Future<bool> _askTieBreak({bool all = false}) async {
    final tb = rules.tieBreaker;
    if (tb.kind != TieBreakKind.value) return true;
    final ask = all && g.leaders.length > 1 ? g.leaders : g.missingTieBreakValues;
    if (ask.isEmpty) return true;
    final label = tb.label.isEmpty ? 'Tiebreak' : tb.label;
    final values = await showScorePad(
      context,
      fields: [
        for (final p in ask)
          ScorePadField(p.name, subtitle: '$label · ${tb.highestWins ? 'more' : 'less'} wins the tie',
              initial: g.tieBreakValues[p.id]),
      ],
      allowNegative: true,
      requireAll: true,
      color: game.color,
    );
    if (values == null || !mounted) return false;
    setState(() {
      for (var i = 0; i < ask.length; i++) {
        g.tieBreakValues[ask[i].id] = values[i]!;
      }
    });
    return true;
  }

  Future<void> _finish() async {
    if (g.hasPending) {
      if (g.pendingComplete) {
        setState(g.commitRound);
      } else {
        final ok = await _confirm(
          title: 'Finish without round ${g.roundCount + 1}?',
          message: 'Not everyone has points for this round yet, so it is left out.',
          confirmLabel: 'Finish game',
          destructive: false,
        );
        if (ok != true || !mounted) return;
        setState(g.clearPending);
      }
    }
    if (!await _askTieBreak() || !mounted) return;
    setState(() {
      g.finished = true;
      g.finishedAt = DateTime.now();
    });
    StatsStorage.saveGame(g.record());
    _confetti.play();
  }

  Future<void> _changeTieBreak() async {
    if (!await _askTieBreak(all: true) || !mounted) return;
    StatsStorage.replaceGame(g.record());
  }

  Future<void> _undoRound() async {
    final ok = await _confirm(
      title: 'Undo round ${g.roundCount}?',
      message: g.hasPending
          ? 'Its points are put back, so you can correct them. The points entered for round ${g.roundCount + 1} are discarded.'
          : 'Its points are put back, so you can correct them.',
      confirmLabel: 'Undo round',
    );
    if (ok == true) setState(g.undoRound);
  }

  // ------------------------------------------------------------- navigation

  bool get _hasScores => g.hasPending || g.scores.values.any((s) => s.any((v) => v != null));

  Future<void> _newGame() async {
    if (!g.finished && _hasScores) {
      final ok = await _confirm(
        title: 'Start a new game?',
        message: 'The scores entered so far will be discarded and not saved to the statistics.',
        confirmLabel: 'New game',
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() => g = CustomGame(_currentType, players));
  }

  Future<void> _changePlayers() async {
    if (!g.finished && _hasScores) {
      final ok = await _confirm(
        title: 'Change players?',
        message: 'The scores entered so far will be discarded and not saved to the statistics.',
        confirmLabel: 'Change players',
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    _discarded = true;
    GameStateStorage.clear();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => StartScreen(initialPlayers: players, game: _currentType)),
    );
  }

  void _openStats() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => StatsScreen(game: _currentType)));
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
        color: game.color,
      );

  void _showRounds() {
    showRoundsTable(
      context,
      players: players,
      roundCount: () => g.roundCount,
      cell: (r, seat) => Text(formatScore(g.scores[players[seat].id]![r])),
      total: (seat) => g.total(players[seat].id),
      onTap: (r, seat) => _editRoundCell(players[seat], r),
    );
  }

  // ----------------------------------------------------------------- build

  String get _subtitle {
    if (g.finished) return 'Game over';
    if (!g.isRounds) return '${g.playersComplete}/${players.length} players entered';
    final round = 'Round ${g.roundCount + 1}';
    return switch (rules.endRule) {
      EndRule.manual => round,
      EndRule.targetScore => '$round · ends at ${rules.endValue} points',
      EndRule.fixedRounds => '$round of ${rules.endValue}',
    };
  }

  AppBar _buildAppBar() {
    final canUndo = g.isRounds && !g.finished && g.roundCount > 0;
    final canFinish = !g.finished && (g.isRounds ? g.roundCount > 0 : g.complete);
    final canChangeTie = g.finished && rules.tieBreaker.kind == TieBreakKind.value && g.leaders.length > 1;
    return gameAppBar(
      title: '${game.emoji} ${game.name}',
      status: _subtitle,
      actions: [
        if (canUndo)
          IconButton(icon: const Icon(Icons.undo), onPressed: _undoRound, tooltip: 'Undo round ${g.roundCount}'),
        if (g.isRounds && g.roundCount > 0)
          IconButton(icon: const Icon(Icons.table_rows_outlined), onPressed: _showRounds, tooltip: 'All rounds'),
        GameMenu(
          items: [
            if (canFinish) GameMenuItem('Finish game now', _finish),
            if (canChangeTie) GameMenuItem('Change ${_tieLabel.toLowerCase()}', _changeTieBreak),
          ],
          onNewGame: _newGame,
          onNewPlayers: _changePlayers,
          onStats: _openStats,
        ),
      ],
    );
  }

  String get _tieLabel {
    final l = rules.tieBreaker.label.trim();
    return l.isEmpty ? 'Tiebreak' : l;
  }

  Widget _buildWinnerBanner() {
    final winners = g.winners;
    String? detail;
    if (g.wonOnTieBreak) {
      detail = switch (rules.tieBreaker.kind) {
        TieBreakKind.category => 'Tie broken by ${rules.categoryById(rules.tieBreaker.categoryId)?.name ?? 'tiebreak'}',
        _ => 'Tie broken by ${_tieLabel.toLowerCase()}',
      };
    } else if (winners.length > 1 && rules.tieBreaker.kind != TieBreakKind.shared) {
      detail = 'Still tied after the tiebreak';
    }
    return WinnerBanner(names: [for (final w in winners) w.name], total: g.total(winners.first.id), detail: detail);
  }

  static const double _rowHeight = 44;

  Widget _cell(String text, {double? width, Color? color, bool bold = false, Color? background, VoidCallback? onTap, double size = 17}) {
    return Material(
      color: background ?? Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: width,
          height: _rowHeight,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color ?? Colors.white,
              fontSize: size,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTable() {
    final rowCount = rules.categories.length;
    const labelWidth = 112.0;
    final leaderIds = (g.finished ? g.winners : (_hasScores ? g.leaders : <Player>[])).map((p) => p.id).toSet();

    return LayoutBuilder(builder: (context, constraints) {
      final colWidth = max(68.0, (constraints.maxWidth - labelWidth) / players.length);
      final width = labelWidth + colWidth * players.length;

      String label(int row) => rules.categories[row].name;

      void tap(Player p, int row) => _enterCategories(p, start: row);

      final header = Container(
        color: Colors.grey[900],
        child: Row(
          children: [
            const SizedBox(width: labelWidth),
            for (var i = 0; i < players.length; i++)
              InkWell(
                onTap: () => _enterCategories(players[i]),
                child: Container(
                  width: colWidth,
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                  child: Column(
                    children: [
                      PlayerAvatar(players: players, seat: i, radius: 16),
                      const SizedBox(height: 2),
                      Text(
                        players[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );

      final rows = ListView.builder(
        itemCount: rowCount,
        itemBuilder: (context, row) => Row(
          children: [
            _cell(label(row), width: labelWidth, color: Colors.white60, size: 14),
            for (final p in players)
              _cell(
                formatScore(g.scores[p.id]![row]),
                width: colWidth,
                color: g.scores[p.id]![row] == null ? Colors.white30 : Colors.white,
                onTap: () => tap(p, row),
              ),
          ],
        ),
      );

      final totals = Container(
        decoration: BoxDecoration(
          color: Colors.grey[900],
          border: const Border(top: BorderSide(color: Colors.white24)),
        ),
        child: Row(
          children: [
            _cell('Σ', width: labelWidth, color: Colors.white60),
            for (final p in players)
              _cell(
                '${g.total(p.id)}',
                width: colWidth,
                bold: true,
                size: 22,
                color: leaderIds.contains(p.id) ? (g.finished ? Colors.amber : Colors.lightGreenAccent) : Colors.white,
              ),
          ],
        ),
      );

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: width,
          height: constraints.maxHeight,
          child: Column(
            children: [
              header,
              Expanded(child: rows),
              totals,
            ],
          ),
        ),
      );
    });
  }

  Widget _buildCards() {
    return ScoreCardList(
      count: players.length,
      itemBuilder: (context, seat, height) {
        final p = players[seat];
        final total = g.total(p.id);
        return PlayerScoreCard(
          players: players,
          seat: seat,
          height: height,
          total: total,
          // Reaching the target is bad only when the lowest score wins.
          overLimit: game.lowestWins && rules.endRule == EndRule.targetScore && total >= rules.endValue,
          round: RoundScore(g.pending[p.id]),
          onTap: () => _enterRound(p),
        );
      },
    );
  }

  Widget _buildResults() {
    final ranked = g.ranked;
    final totals = [for (final p in ranked) g.total(p.id)];
    final winnerIds = g.winners.map((w) => w.id).toSet();
    String? detail(Player p) {
      if (g.isRounds) return null;
      final s = g.scores[p.id]!;
      return [
        for (var i = 0; i < rules.categories.length; i++) '${rules.categories[i].name} ${formatScore(s[i])}',
      ].join(' · ');
    }

    return GameResults(
      players: players,
      onTap: (e) => g.isRounds ? _showRounds() : _enterCategories(players[e.seat], start: 0),
      entries: [
        for (var i = 0; i < ranked.length; i++)
          ResultEntry(
            seat: players.indexOf(ranked[i]),
            total: totals[i],
            rank: g.rank(ranked[i]),
            winner: winnerIds.contains(ranked[i].id),
            detail: detail(ranked[i]),
          ),
      ],
    );
  }

  Widget _buildFooter() {
    if (g.finished) {
      return GameOverActions(color: game.color, onStats: _openStats, onNewPlayers: _changePlayers, onPlayAgain: _newGame);
    }
    if (!g.isRounds) {
      return GameActionBar(children: [
        PrimaryActionButton(
          label: g.complete ? 'Finish game' : 'Enter all scores to finish (${g.playersComplete}/${players.length})',
          onPressed: g.complete ? _finish : null,
          color: game.color,
        ),
      ]);
    }
    final ended = g.endReached;
    if (ended) {
      return GameActionBar(children: [PrimaryActionButton(label: 'Finish game', onPressed: _finish, color: game.color)]);
    }
    return GameActionBar(children: [
      if (rules.endRule == EndRule.manual && (g.roundCount > 0 || g.pendingComplete))
        PrimaryActionButton(
          label: 'Finish game',
          onPressed: _finish,
          // Next to "Next round", finishing is the secondary choice.
          color: Colors.grey[800]!,
        ),
      PrimaryActionButton(
        label: g.pendingComplete ? 'Next round' : 'Enter everyone\'s points to continue',
        onPressed: g.pendingComplete ? _nextRound : null,
        color: game.color,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: _buildAppBar(),
          body: GameBody(
            maxWidth: g.isRounds || g.finished ? 640 : 900,
            child: Column(
              children: [
                if (g.finished) _buildWinnerBanner(),
                Expanded(child: g.finished ? _buildResults() : (g.isRounds ? _buildCards() : _buildTable())),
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
          ),
        ),
      ],
    );
  }
}
