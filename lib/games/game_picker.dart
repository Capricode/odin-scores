import 'package:flutter/material.dart';

import 'custom/custom_game_editor.dart';
import 'game_type.dart';

/// The box of [game], [height] high. Boxes are portrait; the width is
/// fixed so names line up in lists.
class GameBox extends StatelessWidget {
  final GameType game;
  final double height;

  const GameBox(this.game, {super.key, this.height = 72});

  @override
  Widget build(BuildContext context) {
    final emoji = Center(child: Text(game.emoji, style: TextStyle(fontSize: height / 2.4)));
    final box = game.box;
    return SizedBox(
      height: height,
      width: height * 0.75,
      child: box == null
          // Custom games: the emoji on a box in the game's colour.
          ? Container(
              margin: EdgeInsets.symmetric(vertical: height * 0.06),
              decoration: BoxDecoration(
                color: game.color.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(height * 0.1),
                border: Border.all(color: game.color, width: 2),
              ),
              child: emoji,
            )
          : Image.asset(box, fit: BoxFit.contain, errorBuilder: (_, __, ___) => emoji),
    );
  }
}

/// Box and name of a game.
class _GameLabel extends StatelessWidget {
  final GameType game;
  final double boxHeight;

  const _GameLabel(this.game, {required this.boxHeight});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GameBox(game, height: boxHeight),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            game.name,
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

/// Shows the selected game; tapping it opens [showGamePicker]. Takes the same
/// space however many games there are.
class GamePickerButton extends StatelessWidget {
  final GameType game;
  final ValueChanged<GameType> onChanged;

  const GamePickerButton({super.key, required this.game, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.grey[900],
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: game.color, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final picked = await showGamePicker(context, game);
          // A changed custom game has the same id: compare the objects.
          if (picked != null && !identical(picked, game)) onChanged(picked);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              Expanded(child: _GameLabel(game, boxHeight: 72)),
              const Text('Change', style: TextStyle(color: Colors.white70)),
              const Icon(Icons.expand_more, color: Colors.white70),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lets the user pick one of all games, or create one; null when dismissed.
/// When [current] is changed or deleted meanwhile, its new version (or Odin)
/// is returned even if nothing was picked.
Future<GameType?> showGamePicker(BuildContext context, GameType current) async {
  GameType? replacement;
  final picked = await showModalBottomSheet<GameType>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.grey[900],
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) {
        Future<void> openEditor([GameType? game]) async {
          final result = await Navigator.of(context).push<EditorResult>(
            MaterialPageRoute(builder: (_) => CustomGameEditor(game: game)),
          );
          if (result == null || !context.mounted) return;
          if (game == null) {
            // A new game is picked right away.
            Navigator.pop(context, result.saved);
            return;
          }
          if (game == current) replacement = result.saved ?? GameType.odin;
          setSheetState(() {});
        }

        final selected = replacement ?? current;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    'Choose a game',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                for (final g in GameType.values)
                  InkWell(
                    onTap: () => Navigator.pop(context, g),
                    onLongPress: g.isCustom ? () => openEditor(g) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(child: _GameLabel(g, boxHeight: 88)),
                          if (g == selected) Icon(Icons.check_circle, color: g.color, size: 28),
                          if (g.isCustom)
                            IconButton(
                              onPressed: () => openEditor(g),
                              icon: const Icon(Icons.edit, color: Colors.white54),
                              tooltip: 'Edit ${g.name}',
                            ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: OutlinedButton.icon(
                    onPressed: () => openEditor(),
                    icon: const Icon(Icons.add),
                    label: const Text('Create your own game'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'Score any game round by round, or count points per category at the end.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  return picked ?? replacement;
}
