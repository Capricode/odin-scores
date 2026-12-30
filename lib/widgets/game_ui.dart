import 'package:flutter/material.dart';

import '../models/player.dart';
import '../stats/stats_calculator.dart';
import '../utils/avatar_text.dart';

/// Building blocks shared by every game screen, so all games look and behave
/// the same: app bar and menu, player avatars, the main action button, the
/// winner banner, awards and the game-over buttons.

/// Seat colours of player avatars, the same in every game.
const List<Color> playerColors = [
  Colors.deepPurple,
  Colors.blue,
  Colors.green,
  Colors.orange,
  Colors.pink,
  Colors.teal,
  Colors.indigo,
  Colors.cyan,
  Colors.lime,
  Colors.purple,
];

Color playerColor(int seat) => playerColors[seat % playerColors.length];

/// The initials of `players[seat]` on its seat colour.
class PlayerAvatar extends StatelessWidget {
  final List<Player> players;
  final int seat;
  final double radius;

  /// Replaces the seat colour, e.g. red when over the limit.
  final Color? color;

  const PlayerAvatar({super.key, required this.players, required this.seat, this.radius = 20, this.color});

  @override
  Widget build(BuildContext context) {
    final text = buildAvatarText(players, seat);
    return CircleAvatar(
      radius: radius,
      backgroundColor: color ?? playerColor(seat),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * (text.length > 1 ? 0.67 : 0.93),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// An entry of [GameMenu] beyond the standard ones.
class GameMenuItem {
  final String label;
  final VoidCallback onSelected;

  const GameMenuItem(this.label, this.onSelected);
}

/// The ⋮ menu of every game: game-specific entries first, then new game with
/// the same or new players, then statistics.
class GameMenu extends StatelessWidget {
  final List<GameMenuItem> items;
  final VoidCallback onNewGame;
  final VoidCallback onNewPlayers;
  final VoidCallback onStats;

  const GameMenu({
    super.key,
    this.items = const [],
    required this.onNewGame,
    required this.onNewPlayers,
    required this.onStats,
  });

  @override
  Widget build(BuildContext context) {
    final all = [
      ...items,
      GameMenuItem('New game · same players', onNewGame),
      GameMenuItem('New game · new players', onNewPlayers),
      GameMenuItem('Statistics', onStats),
    ];
    return PopupMenuButton<int>(
      tooltip: 'More',
      onSelected: (i) => all[i].onSelected(),
      itemBuilder: (context) => [
        for (var i = 0; i < all.length; i++) PopupMenuItem(value: i, child: Text(all[i].label)),
      ],
    );
  }
}

/// App bar of a game screen: the game's name with its state below.
AppBar gameAppBar({required String title, required String status, List<Widget> actions = const []}) {
  return AppBar(
    toolbarHeight: 52,
    title: Column(
      children: [
        Text(title, overflow: TextOverflow.ellipsis),
        Text(status, style: const TextStyle(color: Colors.white60, fontSize: 13, fontWeight: FontWeight.normal)),
      ],
    ),
    actions: actions,
  );
}

/// Full-width main action at the bottom of a game screen. When disabled,
/// [label] says what is missing.
class PrimaryActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;

  const PrimaryActionButton({super.key, required this.label, required this.onPressed, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          backgroundColor: color,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey[850],
          disabledForegroundColor: Colors.white60,
          textStyle: Theme.of(context).textTheme.labelLarge!.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// The bottom area of a game screen: one or more actions side by side.
class GameActionBar extends StatelessWidget {
  final List<Widget> children;

  const GameActionBar({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: children[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Statistics, new game with new players, and play again: shown when a game
/// is over.
class GameOverActions extends StatelessWidget {
  final Color color;
  final VoidCallback onStats;
  final VoidCallback onNewPlayers;
  final VoidCallback onPlayAgain;

  const GameOverActions({
    super.key,
    required this.color,
    required this.onStats,
    required this.onNewPlayers,
    required this.onPlayAgain,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Row(
          children: [
            IconButton(
              onPressed: onStats,
              icon: const Icon(Icons.bar_chart, color: Colors.white),
              tooltip: 'Statistics',
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onNewPlayers,
                icon: const Icon(Icons.group_add),
                label: const Text('New players'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: onPlayAgain,
                icon: const Icon(Icons.replay),
                label: const Text('Play again'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Who won, at the top of a finished game.
class WinnerBanner extends StatelessWidget {
  final List<String> names;
  final int total;

  /// A second line, e.g. how a tie was broken.
  final String? detail;

  const WinnerBanner({super.key, required this.names, required this.total, this.detail});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.green.shade900,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.emoji_events, size: 28, color: Colors.amber),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${names.join(' & ')} ${names.length > 1 ? 'win' : 'wins'}! · $total',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (detail != null) Text(detail!, style: TextStyle(color: Colors.green.shade100, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Awards of a finished game, two per row.
class AwardChips extends StatelessWidget {
  final List<Award> awards;

  const AwardChips({super.key, required this.awards});

  @override
  Widget build(BuildContext context) {
    if (awards.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: LayoutBuilder(builder: (context, constraints) {
        final width = ((constraints.maxWidth - 8) / 2).clamp(140.0, 400.0);
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in awards)
              Container(
                width: width,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(10)),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: '${a.emoji} ${a.title}\n',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    TextSpan(text: a.detail, style: const TextStyle(color: Colors.white70)),
                    TextSpan(
                      text: '\n${a.explanation}',
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ]),
                  style: const TextStyle(fontSize: 13),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        );
      }),
    );
  }
}

/// A titled group of content without a box: a heading, the content and a
/// thin line below, like the rows of the score sheet.
class FlatSection extends StatelessWidget {
  final String title;
  final String? note;
  final List<Widget> children;

  const FlatSection({super.key, required this.title, this.note, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white12))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note!, style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ],
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

/// Asks before an action; true when confirmed. [destructive] actions get a
/// red button, others [color].
Future<bool?> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = true,
  Color color = Colors.deepPurple,
  Widget? content,
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: content ?? Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          style: TextButton.styleFrom(foregroundColor: Colors.white70),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: destructive ? Colors.red.shade700 : color,
            foregroundColor: Colors.white,
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

/// The body of a game screen: full width on phones, centred and capped on
/// tablets and desktops so cards and buttons don't stretch across the screen.
class GameBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const GameBody({super.key, required this.child, this.maxWidth = 640});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: box.maxWidth < maxWidth ? box.maxWidth : maxWidth,
          height: box.maxHeight,
          child: child,
        ),
      ),
    );
  }
}

/// One player in the results of a finished game.
class ResultEntry {
  final int seat;
  final int total;

  /// 1 for the best; tied players share a rank.
  final int rank;
  final bool winner;

  /// Over the game's limit (e.g. 15 in Odin): the total is shown in red.
  final bool overLimit;

  /// A second line, e.g. points per category.
  final String? detail;

  /// Leaving after this game (Odin): struck through.
  final bool leaving;

  const ResultEntry({
    required this.seat,
    required this.total,
    required this.rank,
    required this.winner,
    this.overLimit = false,
    this.detail,
    this.leaving = false,
  });
}

/// The ranks for [totals] (by seat), best first: tied totals share a rank.
List<int> ranksOf(List<int> totals, {required bool lowestWins}) => [
      for (final t in totals) 1 + totals.where((o) => lowestWins ? o < t : o > t).length,
    ];

/// Results of a finished game: one compact row per player, best first,
/// with the awards below. Scrolls when there are many players.
class GameResults extends StatelessWidget {
  final List<Player> players;

  /// Best first.
  final List<ResultEntry> entries;
  final List<Award> awards;
  final void Function(ResultEntry entry)? onTap;
  final void Function(ResultEntry entry)? onLongPress;

  const GameResults({
    super.key,
    required this.players,
    required this.entries,
    this.awards = const [],
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        for (final e in entries) _row(e),
        const SizedBox(height: 6),
        if (awards.isNotEmpty) AwardChips(awards: awards),
      ],
    );
  }

  Widget _row(ResultEntry e) {
    final player = players[e.seat];
    final dim = e.leaving;
    // Plain rows like the score sheet; winners get an amber tint and bar.
    return Material(
      color: e.winner ? Colors.amber.withValues(alpha: 0.10) : Colors.transparent,
      child: InkWell(
        onTap: onTap == null ? null : () => onTap!(e),
        onLongPress: onLongPress == null ? null : () => onLongPress!(e),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: e.winner ? Colors.amber.shade600 : Colors.transparent, width: 3),
              bottom: const BorderSide(color: Colors.white12),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(13, 12, 16, 12),
          child: Row(
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  '${e.rank}',
                  style: TextStyle(
                    color: e.winner ? Colors.amber : Colors.white54,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Opacity(
                opacity: dim ? 0.4 : 1,
                child: PlayerAvatar(players: players, seat: e.seat, radius: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            player.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: dim ? Colors.white38 : Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              decoration: dim ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                        if (e.winner && !dim) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.emoji_events, color: Colors.amber, size: 20),
                        ],
                      ],
                    ),
                    if (dim)
                      const Text('leaving · long-press to keep', style: TextStyle(color: Colors.white38, fontSize: 13))
                    else if (e.detail != null)
                      Text(e.detail!, style: const TextStyle(color: Colors.white60, fontSize: 13)),
                  ],
                ),
              ),
              Text(
                '${e.total}',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: dim
                      ? Colors.white38
                      : e.overLimit
                          ? Colors.red.shade300
                          : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The players of a round game, one row each, from the top. Rows grow a
/// little on tall screens but never balloon; with many players they scroll.
class ScoreCardList extends StatelessWidget {
  final int count;

  /// Builds card [index]; [height] is the card's height, for sizing it.
  final Widget Function(BuildContext context, int index, double height) itemBuilder;

  const ScoreCardList({super.key, required this.count, required this.itemBuilder});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = (constraints.maxHeight / count).clamp(68.0, 88.0);
        return ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: count,
          itemExtent: height,
          itemBuilder: (context, i) => itemBuilder(context, i, height),
        );
      },
    );
  }
}

/// One player of a round game, as a row of a plain list: avatar, name, this
/// round's entry and the total. Tap to enter points.
class PlayerScoreCard extends StatelessWidget {
  final List<Player> players;
  final int seat;
  final double height;
  final int total;

  /// At or over the game's limit: red tint and a red total.
  final bool overLimit;

  /// Marks the card, e.g. who said "Wake up!" in Sen.
  final Color? highlight;

  /// Starts the round: a star on the avatar.
  final bool startPlayer;

  /// Games won in a row; shown from 2.
  final int streak;

  /// This round's entry, usually a [RoundScore].
  final Widget? round;

  /// A button of the game before the round entry, e.g. Sen's alarm.
  final Widget? action;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const PlayerScoreCard({
    super.key,
    required this.players,
    required this.seat,
    required this.height,
    required this.total,
    this.overLimit = false,
    this.highlight,
    this.startPlayer = false,
    this.streak = 0,
    this.round,
    this.action,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    const base = Colors.black;
    final tint = overLimit ? Colors.red : highlight;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PlayerAvatar(players: players, seat: seat, radius: 22),
              if (startPlayer)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Tooltip(
                    message: 'Starts this round',
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade600,
                        shape: BoxShape.circle,
                        border: Border.all(color: base, width: 2),
                      ),
                      child: const Icon(Icons.star, color: Colors.white, size: 12),
                    ),
                  ),
                ),
              if (streak >= 2)
                Positioned(
                  bottom: -5,
                  right: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(8)),
                    child: Text('🔥$streak', style: const TextStyle(fontSize: 11, color: Colors.white)),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              players[seat].name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (action != null) ...[action!, const SizedBox(width: 8)],
          if (round != null) round!,
          SizedBox(
            width: 64,
            child: Text(
              '$total',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: overLimit ? Colors.red.shade200 : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
    // A marked row gets a tint and an accent bar on the left.
    return Material(
      color: tint == null ? Colors.transparent : tint.withValues(alpha: 0.14),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: tint ?? Colors.transparent, width: 3)),
          ),
          child: Column(
            children: [
              Expanded(child: row),
              const Divider(height: 1, thickness: 1, indent: 74, color: Colors.white12),
            ],
          ),
        ),
      ),
    );
  }
}

/// This round's points on a [PlayerScoreCard]: a "+3" pill, or an empty
/// "+" pill while nothing is entered.
class RoundScore extends StatelessWidget {
  final int? value;
  final Color? color;

  /// A small line below, e.g. how the score came about.
  final String? note;

  const RoundScore(this.value, {super.key, this.color, this.note});

  @override
  Widget build(BuildContext context) {
    final v = value;
    final c = color ?? Colors.green.shade300;
    final pill = Container(
      height: 30,
      constraints: const BoxConstraints(minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: v == null ? null : c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(15),
        border: v == null ? Border.all(color: Colors.white24) : null,
      ),
      child: v == null
          ? const Icon(Icons.add, size: 18, color: Colors.white54)
          : Text(
              v < 0 ? '−${-v}' : '+$v',
              style: TextStyle(fontSize: 16, color: c, fontWeight: FontWeight.w700),
            ),
    );
    if (note == null) return pill;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [pill, const SizedBox(height: 2), Text(note!, style: TextStyle(fontSize: 11, color: c))],
    );
  }
}

/// A score as shown in tables: "−4" for negative ones, "–" when missing.
String formatScore(int? v) => v == null ? '–' : (v < 0 ? '−${-v}' : '$v');

/// All rounds of a game in a sheet: one row per round, the totals below.
/// With [onTap], a score can be tapped to correct it; the table updates
/// once the returned future completes.
Future<void> showRoundsTable(
  BuildContext context, {
  required List<Player> players,
  required int Function() roundCount,
  required Widget Function(int round, int seat) cell,
  required int Function(int seat) total,
  Future<void> Function(int round, int seat)? onTap,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) {
        DataCell dataCell(int round, int seat) => DataCell(
              cell(round, seat),
              onTap: onTap == null
                  ? null
                  : () async {
                      await onTap(round, seat);
                      if (context.mounted) setSheetState(() {});
                    },
            );
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
              minWidth: double.infinity,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('All rounds', style: Theme.of(context).textTheme.titleMedium),
                  if (onTap != null)
                    const Text('Tap a score to correct it.', style: TextStyle(color: Colors.white60, fontSize: 13)),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 18,
                      headingTextStyle: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
                      dataTextStyle: const TextStyle(color: Colors.white, fontSize: 15),
                      columns: [
                        const DataColumn(label: Text('#')),
                        for (final p in players) DataColumn(label: Text(p.name), numeric: true),
                      ],
                      rows: [
                        for (var r = 0; r < roundCount(); r++)
                          DataRow(cells: [
                            DataCell(Text('${r + 1}', style: const TextStyle(color: Colors.white54))),
                            for (var s = 0; s < players.length; s++) dataCell(r, s),
                          ]),
                        DataRow(cells: [
                          const DataCell(Text('Σ', style: TextStyle(color: Colors.white54))),
                          for (var s = 0; s < players.length; s++)
                            DataCell(Text(formatScore(total(s)), style: const TextStyle(fontWeight: FontWeight.bold))),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
